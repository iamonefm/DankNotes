import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: treeEngine

    required property var settingsStore
    required property var noteIO
    property var treeModel: new Array()
    property var globalSearchResults: new Array()
    property var vaultTreesCache: ({
    })
    property var vaultCollapsedDirs: ({
    })
    property var tagsModel: new Array()
    property var backlinksModel: new Array()
    property string searchQuery: ""
    property bool initialTreeApplied: false
    property bool programmaticTreeSync: false
    property int currentTreeIndex: -1
    property var pinnedAnchorTarget: null
    property string selectedDir: ""
    property int scanningVaultIndex: 0
    property bool isGlobalSearchScan: false
    property string pendingNoteAfterSwitch: ""
    property var collapsedDirs: {
        var key = String(settingsStore.activeVaultIndex);
        return vaultCollapsedDirs[key] || ({
        });
    }
    readonly property var availableDirs: {
        var dirs = [""];
        if (Array.isArray(treeModel)) {
            for (var i = 0; i < treeModel.length; i++) {
                if (treeModel[i].isDir)
                    dirs.push(treeModel[i].relPath);

            }
        }
        return dirs;
    }
    readonly property var visibleTreeModel: {
        var vaultsCount = settingsStore.vaults.length;
        // Режим поиска (глобальный по всем хранилищам при vaultsCount > 1)
        if (searchQuery.trim() !== "") {
            if (vaultsCount > 1)
                return globalSearchResults;

            var singleSearch = new Array();
            for (var s = 0; s < treeModel.length; s++) {
                var sItem = treeModel[s];
                singleSearch.push({
                    "nodeType": "item",
                    "vaultIndex": settingsStore.activeVaultIndex,
                    "vaultBadge": "",
                    "name": sItem.name,
                    "relPath": sItem.relPath,
                    "isDir": sItem.isDir,
                    "isPinned": !sItem.isDir && settingsStore.isNotePinned(sItem.relPath, settingsStore.activeVaultIndex),
                    "depth": 0,
                    "hasDividerAfter": false
                });
            }
            return singleSearch;
        }
        var pinnedHeader = buildPinnedHeaderItems();
        var mode = settingsStore.vaultDisplayMode;
        var activeIdx = settingsStore.activeVaultIndex;
        // Режим 1: Селектор (закреплённые сверху + активное хранилище)
        if (vaultsCount <= 1 || mode === "pill")
            return pinnedHeader.concat(buildFilteredForVault(activeIdx, treeModel));

        // Режим 2: Дерево (закреплённые сверху + корневые узлы хранилищ)
        var res = pinnedHeader.slice();
        for (var r = 0; r < vaultsCount; r++) {
            var isExpanded = settingsStore.isVaultExpanded(r);
            res.push({
                "nodeType": "vault_anchor",
                "vaultIndex": r,
                "vaultBadge": "",
                "name": settingsStore.vaultDisplayName(r),
                "relPath": "",
                "isDir": true,
                "isPinned": false,
                "isVaultExpanded": isExpanded,
                "depth": 0,
                "hasDividerAfter": false
            });
            if (isExpanded) {
                var vItems = (r === activeIdx) ? treeModel : (vaultTreesCache[String(r)] || new Array());
                var filtered = buildFilteredForVault(r, vItems);
                for (var c = 0; c < filtered.length; c++) {
                    var child = filtered[c];
                    res.push({
                        "nodeType": "item",
                        "vaultIndex": r,
                        "vaultBadge": "",
                        "name": child.name,
                        "relPath": child.relPath,
                        "isDir": child.isDir,
                        "isPinned": child.isPinned,
                        "depth": child.depth + 1,
                        "hasDividerAfter": false
                    });
                }
            }
        }
        return res;
    }
    readonly property bool hasAnyExpandedDir: {
        if (!Array.isArray(treeModel))
            return false;

        var cMap = vaultCollapsedDirs[String(settingsStore.activeVaultIndex)] || ({
        });
        for (var i = 0; i < treeModel.length; i++) {
            if (treeModel[i].isDir && !cMap[treeModel[i].relPath])
                return true;

        }
        return false;
    }

    signal treeSynced(int index)

    function buildFilteredForVault(vIdx, rawItems) {
        var out = new Array();
        if (!Array.isArray(rawItems))
            return out;

        var cMap = vaultCollapsedDirs[String(vIdx)] || ({
        });
        var collapsedPrefixes = new Array();
        for (var k in cMap) {
            if (cMap[k])
                collapsedPrefixes.push(k + "/");

        }
        for (var i = 0; i < rawItems.length; i++) {
            var item = rawItems[i];
            var hidden = false;
            for (var j = 0; j < collapsedPrefixes.length; j++) {
                if (item.relPath.startsWith(collapsedPrefixes[j])) {
                    hidden = true;
                    break;
                }
            }
            if (!hidden) {
                var pinned = !item.isDir && settingsStore.isNotePinned(item.relPath, vIdx);
                out.push({
                    "nodeType": "item",
                    "vaultIndex": vIdx,
                    "vaultBadge": "",
                    "name": item.name,
                    "relPath": item.relPath,
                    "isDir": item.isDir,
                    "isPinned": pinned,
                    "depth": item.depth,
                    "hasDividerAfter": false
                });
            }
        }
        return out;
    }

    function buildPinnedHeaderItems() {
        var res = new Array();
        var vaultsCount = settingsStore.vaults.length;
        var mode = settingsStore.vaultDisplayMode;
        var activeIdx = settingsStore.activeVaultIndex;
        var isMultiTree = (vaultsCount > 1 && mode === "tree_roots");
        for (var v = 0; v < vaultsCount; v++) {
            if (!isMultiTree && v !== activeIdx)
                continue;

            var vaultObj = settingsStore.vaults[v];
            var pins = (vaultObj && Array.isArray(vaultObj.pinned)) ? vaultObj.pinned : new Array();
            if (pins.length === 0)
                continue;

            var vItems = (v === activeIdx) ? treeModel : (vaultTreesCache[String(v)] || new Array());
            var nameMap = ({
            });
            for (var j = 0; j < vItems.length; j++) {
                if (!vItems[j].isDir)
                    nameMap[vItems[j].relPath] = vItems[j].name;

            }
            for (var p = 0; p < pins.length; p++) {
                var rel = pins[p];
                var dispName = nameMap[rel];
                if (!dispName) {
                    // Если кэш соседнего хранилища ещё не загружен, извлекаем имя из пути
                    var base = rel.split("/").pop();
                    dispName = base.replace(new RegExp("\\.(md|norg)$", "i"), "");
                }
                res.push({
                    "nodeType": "pinned",
                    "vaultIndex": v,
                    "vaultBadge": isMultiTree ? settingsStore.vaultDisplayName(v) : "",
                    "name": dispName,
                    "relPath": rel,
                    "isDir": false,
                    "isPinned": true,
                    "depth": 0,
                    "hasDividerAfter": false
                });
            }
        }
        if (res.length > 0)
            res[res.length - 1].hasDividerAfter = true;

        return res;
    }

    function setCollapsedForVault(vIdx, nextMap) {
        var nextAll = Object.assign({
        }, vaultCollapsedDirs);
        nextAll[String(vIdx)] = nextMap;
        vaultCollapsedDirs = nextAll;
    }

    function applyFolderStateForNote(relPath) {
        var activeAncestors = ({
        });
        if (relPath && relPath.indexOf("/") !== -1) {
            var parts = relPath.split("/");
            var acc = "";
            for (var i = 0; i < parts.length - 1; i++) {
                acc = acc ? (acc + "/" + parts[i]) : parts[i];
                activeAncestors[acc] = true;
            }
            selectedDir = acc;
        } else {
            selectedDir = "";
        }
        var nextCollapsed = ({
        });
        for (var j = 0; j < treeModel.length; j++) {
            var item = treeModel[j];
            if (item.isDir && !activeAncestors[item.relPath])
                nextCollapsed[item.relPath] = true;

        }
        setCollapsedForVault(settingsStore.activeVaultIndex, nextCollapsed);
    }

    function syncTreeToNote(relPath) {
        if (!relPath)
            return ;

        var vIdx = settingsStore.activeVaultIndex;
        if (relPath.indexOf("/") !== -1) {
            var parts = relPath.split("/");
            var acc = "";
            var nextCollapsed = Object.assign({
            }, vaultCollapsedDirs[String(vIdx)] || ({
            }));
            var changed = false;
            for (var i = 0; i < parts.length - 1; i++) {
                acc = acc ? (acc + "/" + parts[i]) : parts[i];
                if (nextCollapsed[acc]) {
                    delete nextCollapsed[acc];
                    changed = true;
                }
            }
            if (changed)
                setCollapsedForVault(vIdx, nextCollapsed);

            selectedDir = acc;
        } else {
            selectedDir = "";
        }
        Qt.callLater(function() {
            var list = visibleTreeModel;
            var anchor = treeEngine.pinnedAnchorTarget;
            // 1. Если навигация идёт по блоку закреплённых заметок — держим курсор строго в нём
            if (anchor && anchor.vaultIndex === vIdx && anchor.relPath === relPath) {
                for (var p = 0; p < list.length; p++) {
                    if (list[p].nodeType === "pinned" && list[p].vaultIndex === vIdx && list[p].relPath === relPath) {
                        programmaticTreeSync = true;
                        treeSynced(p);
                        programmaticTreeSync = false;
                        return ;
                    }
                }
            }
            // 2. Во всех остальных случаях синхронизируем только с основным деревом (nodeType === "item")
            for (var j = 0; j < list.length; j++) {
                if (list[j].nodeType === "item" && list[j].vaultIndex === vIdx && !list[j].isDir && list[j].relPath === relPath) {
                    programmaticTreeSync = true;
                    treeSynced(j);
                    programmaticTreeSync = false;
                    break;
                }
            }
        });
    }

    function toggleDirCollapse(dirRelPath, vaultIdx) {
        var vIdx = (vaultIdx !== undefined) ? vaultIdx : settingsStore.activeVaultIndex;
        var next = Object.assign({
        }, vaultCollapsedDirs[String(vIdx)] || ({
        }));
        if (next[dirRelPath])
            delete next[dirRelPath];
        else
            next[dirRelPath] = true;
        setCollapsedForVault(vIdx, next);
    }

    function toggleCollapseAllDirs() {
        var vIdx = settingsStore.activeVaultIndex;
        if (hasAnyExpandedDir) {
            var next = ({
            });
            for (var i = 0; i < treeModel.length; i++) {
                if (treeModel[i].isDir)
                    next[treeModel[i].relPath] = true;

            }
            setCollapsedForVault(vIdx, next);
        } else {
            setCollapsedForVault(vIdx, ({
            }));
        }
    }

    function runGlobalSearch() {
        isGlobalSearchScan = true;
        scanningVaultIndex = settingsStore.activeVaultIndex;
        var vaultEntries = new Array();
        for (var i = 0; i < settingsStore.vaults.length; i++) {
            vaultEntries.push({
                "index": i,
                "name": settingsStore.vaultDisplayName(i),
                "dir": settingsStore.resolvePath(settingsStore.vaults[i].path)
            });
        }
        var pyGlobal = ["import os, sys, json", "args = iter(sys.argv)", "next(args)", "vaults_raw = next(args)", "raw_q = next(args)", "norg_flag = next(args)", "query = raw_q.strip().lower()", "norg = (norg_flag == '1')", "exts = ('.md', '.norg') if norg else ('.md',)", "vaults = json.loads(vaults_raw)", "all_reals = [os.path.realpath(v['dir']) for v in vaults]", "items = list()", "for v in vaults:", "    v_idx = v['index']", "    v_name = v['name']", "    v_dir = v['dir']", "    if not os.path.isdir(v_dir): continue", "    v_real = os.path.realpath(v_dir)", "    excluded = set(r for r in all_reals if r != v_real)", "    for r, dirs, files in os.walk(v_dir):", "        dirs[:] = sorted([d for d in dirs if not d.startswith('.') and os.path.realpath(os.path.join(r, d)) not in excluded], key=lambda x: x.lower())", "        for fn in sorted(files, key=lambda x: x.lower()):", "            if fn.startswith('.') or not fn.lower().endswith(exts): continue", "            full = os.path.join(r, fn)", "            rel = os.path.relpath(full, v_dir).replace(chr(92), '/')", "            disp = fn[:-5] if fn.lower().endswith('.norg') else fn[:-3]", "            matched = query in disp.lower() or query in rel.lower()", "            if not matched:", "                try:", "                    with open(full, 'r', encoding='utf-8', errors='ignore') as f:", "                        matched = query in f.read().lower()", "                except Exception:", "                    pass", "            if matched:", "                items.append({'nodeType': 'item', 'vaultIndex': v_idx, 'vaultBadge': v_name, 'name': disp, 'relPath': rel, 'isDir': False, 'isPinned': False, 'depth': 0, 'hasDividerAfter': False})", "print(json.dumps({'globalSearch': True, 'items': items}, ensure_ascii=False))"].join("\n");
        treeProc.command = ["python3", "-c", pyGlobal, JSON.stringify(vaultEntries), searchQuery, settingsStore.enableNorg ? "1" : "0"];
        treeProc.running = true;
    }

    function refreshTreeForVault(vIdx) {
        if (searchQuery.trim() !== "" && settingsStore.vaults.length > 1) {
            runGlobalSearch();
            return ;
        }
        isGlobalSearchScan = false;
        scanningVaultIndex = vIdx;
        var targetDir = settingsStore.resolvePath(settingsStore.vaults[vIdx].path);
        var pyTree = ["import os, sys, json", "args = iter(sys.argv)", "next(args)", "vault = next(args)", "raw_q = next(args)", "norg_flag = next(args)", "all_vaults_raw = next(args)", "query = raw_q.strip().lower()", "norg = (norg_flag == '1')", "os.makedirs(vault, exist_ok=True)", "vault_real = os.path.realpath(vault)", "excluded_roots = set()", "try:", "    for v in json.loads(all_vaults_raw):", "        vr = os.path.realpath(v)", "        if vr != vault_real:", "            excluded_roots.add(vr)", "except Exception:", "    pass", "exts = ('.md', '.norg') if norg else ('.md',)", "items = list()", "def walk(cur, depth):", "    try:", "        entries = sorted(os.listdir(cur), key=lambda x: (not os.path.isdir(os.path.join(cur, x)), x.lower()))", "    except Exception:", "        return", "    for e in entries:", "        if e.startswith('.'): continue", "        full = os.path.join(cur, e)", "        rel = os.path.relpath(full, vault).replace(chr(92), '/')", "        if os.path.isdir(full):", "            if os.path.realpath(full) in excluded_roots:", "                continue", "            if not query:", "                items.append({'name': e, 'relPath': rel, 'isDir': True, 'depth': depth})", "            walk(full, depth + 1)", "        elif e.lower().endswith(exts):", "            disp = e[:-5] if e.lower().endswith('.norg') else e[:-3]", "            if query:", "                matched = query in disp.lower() or query in rel.lower()", "                if not matched:", "                    try:", "                        with open(full, 'r', encoding='utf-8', errors='ignore') as f:", "                            matched = query in f.read().lower()", "                    except Exception:", "                        pass", "                if not matched: continue", "            items.append({'name': disp, 'relPath': rel, 'isDir': False, 'depth': 0 if query else depth})", "walk(vault, 0)", "print(json.dumps({'items': items, 'tags': list()}, ensure_ascii=False))"].join("\n");
        treeProc.command = ["python3", "-c", pyTree, targetDir, searchQuery, settingsStore.enableNorg ? "1" : "0", JSON.stringify(settingsStore.allResolvedVaultDirs)];
        treeProc.running = true;
    }

    function refreshTree() {
        refreshTreeForVault(settingsStore.activeVaultIndex);
    }

    function refreshBacklinks() {
        var curRel = noteIO.currentRelPath;
        if (!curRel) {
            backlinksModel = new Array();
            return ;
        }
        var pyBacklinks = ["import os, sys, json, re", "args = iter(sys.argv)", "next(args)", "vault = next(args)", "cur_rel = next(args)", "norg_flag = next(args)", "all_vaults_raw = next(args)", "norg = (norg_flag == '1')", "vault_real = os.path.realpath(vault)", "excluded_roots = set()", "try:", "    for v in json.loads(all_vaults_raw):", "        vr = os.path.realpath(v)", "        if vr != vault_real:", "            excluded_roots.add(vr)", "except Exception:", "    pass", "exts = ('.md', '.norg') if norg else ('.md',)", "def strip_ext(p):", "    return p[:-5] if p.lower().endswith('.norg') else (p[:-3] if p.lower().endswith('.md') else p)", "cur_clean = strip_ext(cur_rel).lower()", "cur_base = os.path.basename(cur_clean)", "bs = chr(92)", "wiki_re = re.compile(bs + '[' + bs + '[([^' + bs + ']]+)' + bs + ']' + bs + ']')", "norg_re = re.compile(bs + '{:([^:}]+):' + bs + '}')", "res = list()", "for r, dirs, files in os.walk(vault):", "    dirs[:] = [d for d in dirs if not d.startswith('.') and os.path.realpath(os.path.join(r, d)) not in excluded_roots]", "    for fn in sorted(files):", "        if not fn.lower().endswith(exts): continue", "        full = os.path.join(r, fn)", "        rel = os.path.relpath(full, vault).replace(chr(92), '/')", "        if rel == cur_rel: continue", "        try:", "            with open(full, 'r', encoding='utf-8', errors='ignore') as f:", "                txt = f.read()", "        except Exception:", "            continue", "        matched = False", "        for m in wiki_re.finditer(txt):", "            t = strip_ext(m.group(1).split('|').pop(0).strip()).lower()", "            if t == cur_clean or ('/' not in t and t == cur_base):", "                matched = True; break", "        if not matched and norg:", "            for m in norg_re.finditer(txt):", "                raw_t = m.group(1).strip()", "                if raw_t.startswith('$/'): raw_t = raw_t[2:]", "                t = strip_ext(raw_t).lower()", "                if t == cur_clean or ('/' not in t and t == cur_base):", "                    matched = True; break", "        if matched:", "            res.append({'name': os.path.basename(strip_ext(rel)), 'relPath': rel})", "print(json.dumps(res, ensure_ascii=False))"].join("\n");
        backlinksProc.command = ["python3", "-c", pyBacklinks, settingsStore.resolvedVaultDir, curRel, settingsStore.enableNorg ? "1" : "0", JSON.stringify(settingsStore.allResolvedVaultDirs)];
        backlinksProc.running = true;
    }

    visible: false

    Process {
        id: treeProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text);
                    var items = Array.isArray(parsed) ? parsed : (parsed.items || new Array());
                    if (parsed && parsed.globalSearch === true) {
                        treeEngine.globalSearchResults = items;
                        return ;
                    }
                    var scannedIdx = treeEngine.scanningVaultIndex;
                    var nextCache = Object.assign({
                    }, treeEngine.vaultTreesCache);
                    nextCache[String(scannedIdx)] = items;
                    treeEngine.vaultTreesCache = nextCache;
                    if (scannedIdx !== settingsStore.activeVaultIndex)
                        return ;

                    if (Array.isArray(parsed.tags))
                        treeEngine.tagsModel = parsed.tags;

                    treeEngine.treeModel = items;
                    if (!treeEngine.initialTreeApplied) {
                        treeEngine.initialTreeApplied = true;
                        settingsStore.ensureVaultExpanded(scannedIdx);
                        var targetNote = treeEngine.pendingNoteAfterSwitch || noteIO.currentRelPath || settingsStore.savedLastNote;
                        treeEngine.pendingNoteAfterSwitch = "";
                        var found = false;
                        if (targetNote !== "") {
                            for (var i = 0; i < items.length; i++) {
                                if (!items[i].isDir && items[i].relPath === targetNote) {
                                    found = true;
                                    break;
                                }
                            }
                        }
                        if (!found) {
                            targetNote = "";
                            for (var j = 0; j < items.length; j++) {
                                if (!items[j].isDir) {
                                    targetNote = items[j].relPath;
                                    break;
                                }
                            }
                        }
                        treeEngine.applyFolderStateForNote(targetNote);
                        if (targetNote !== "" && noteIO.currentRelPath !== targetNote) {
                            noteIO.loadNote(targetNote);
                        } else if (targetNote !== "") {
                            treeEngine.syncTreeToNote(targetNote);
                        } else {
                            noteIO.currentRelPath = "";
                            noteIO.currentTitle = "";
                            noteIO.currentContent = "";
                            noteIO.isDirty = false;
                            treeEngine.backlinksModel = new Array();
                        }
                    } else if (noteIO.currentRelPath !== "" && treeEngine.searchQuery.trim() === "") {
                        treeEngine.syncTreeToNote(noteIO.currentRelPath);
                    }
                } catch (e) {
                }
            }
        }

    }

    Process {
        id: backlinksProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text);
                    if (Array.isArray(parsed))
                        treeEngine.backlinksModel = parsed;

                } catch (e) {
                }
            }
        }

    }

}

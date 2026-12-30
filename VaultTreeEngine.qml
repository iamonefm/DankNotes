import QtQuick
import Quickshell.Io

Item {
    id: treeEngine

    property var queuedScanRequest: null
    property string queuedBacklinksRelPath: ""
    required property var settingsStore
    required property var noteIO
    property var treeModel: new Array()
    property var globalSearchResults: new Array()
    property var vaultTagsCache: ({
    })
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
    property int pendingRestoreTreeIndex: -1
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
            for (let i = 0; i < treeModel.length; i++) {
                if (treeModel[i].isDir)
                    dirs.push(treeModel[i].relPath);

            }
        }
        return dirs;
    }
    readonly property var visibleTreeModel: {
        var vaultsCount = settingsStore.vaults.length;
        if (searchQuery.trim() !== "") {
            if (vaultsCount > 1)
                return globalSearchResults;

            const singleSearch = new Array();
            for (let s = 0; s < treeModel.length; s++) {
                const sItem = treeModel[s];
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
        if (vaultsCount <= 1 || mode === "pill")
            return pinnedHeader.concat(buildFilteredForVault(activeIdx, treeModel));

        var res = pinnedHeader.slice();
        for (let r = 0; r < vaultsCount; r++) {
            const isExpanded = settingsStore.isVaultExpanded(r);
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
                const vItems = (r === activeIdx) ? treeModel : (vaultTreesCache[String(r)] || new Array());
                const filtered = buildFilteredForVault(r, vItems);
                for (let c = 0; c < filtered.length; c++) {
                    const child = filtered[c];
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
        for (let i = 0; i < treeModel.length; i++) {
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
        for (let k in cMap) {
            if (cMap[k])
                collapsedPrefixes.push(k + "/");

        }
        for (let i = 0; i < rawItems.length; i++) {
            let item = rawItems[i];
            let hidden = false;
            for (let j = 0; j < collapsedPrefixes.length; j++) {
                if (item.relPath.startsWith(collapsedPrefixes[j])) {
                    hidden = true;
                    break;
                }
            }
            if (!hidden) {
                const pinned = !item.isDir && settingsStore.isNotePinned(item.relPath, vIdx);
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
        for (let v = 0; v < vaultsCount; v++) {
            if (!isMultiTree && v !== activeIdx)
                continue;

            const vaultObj = settingsStore.vaults[v];
            const pins = (vaultObj && Array.isArray(vaultObj.pinned)) ? vaultObj.pinned : new Array();
            if (pins.length === 0)
                continue;

            const vItems = (v === activeIdx) ? treeModel : (vaultTreesCache[String(v)] || new Array());
            const nameMap = ({
            });
            for (let j = 0; j < vItems.length; j++) {
                if (!vItems[j].isDir)
                    nameMap[vItems[j].relPath] = vItems[j].name;

            }
            for (let p = 0; p < pins.length; p++) {
                const rel = pins[p];
                let dispName = nameMap[rel];
                if (!dispName) {
                    const base = rel.split("/").pop();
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
            const parts = relPath.split("/");
            let acc = "";
            for (let i = 0; i < parts.length - 1; i++) {
                acc = acc ? (acc + "/" + parts[i]) : parts[i];
                activeAncestors[acc] = true;
            }
            selectedDir = acc;
        } else {
            selectedDir = "";
        }
        var nextCollapsed = ({
        });
        for (let j = 0; j < treeModel.length; j++) {
            const item = treeModel[j];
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
            const parts = relPath.split("/");
            let acc = "";
            const nextCollapsed = Object.assign({
            }, vaultCollapsedDirs[String(vIdx)] || ({
            }));
            let changed = false;
            for (let i = 0; i < parts.length - 1; i++) {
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
            var list = visibleTreeModel || [];
            var anchor = treeEngine.pinnedAnchorTarget;
            if (anchor && anchor.vaultIndex === vIdx && anchor.relPath === relPath) {
                for (let p = 0; p < list.length; p++) {
                    if (list[p].nodeType === "pinned" && list[p].vaultIndex === vIdx && list[p].relPath === relPath) {
                        programmaticTreeSync = true;
                        treeSynced(p);
                        programmaticTreeSync = false;
                        return ;
                    }
                }
            }
            for (let j = 0; j < list.length; j++) {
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
            const next = ({
            });
            for (let i = 0; i < treeModel.length; i++) {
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
        if (treeProc.running) {
            queuedScanRequest = {
                "global": true
            }; // или { global: false, vaultIndex: vIdx }
            return ;
        }
        isGlobalSearchScan = true;
        scanningVaultIndex = settingsStore.activeVaultIndex;
        var vaultEntries = new Array();
        for (let i = 0; i < settingsStore.vaults.length; i++) {
            vaultEntries.push({
                "index": i,
                "name": settingsStore.vaultDisplayName(i),
                "dir": settingsStore.resolvePath(settingsStore.vaults[i].path)
            });
        }
        var pyGlobal = ["import os, sys, json", "args = iter(sys.argv)", "next(args)", "vaults_raw = next(args)", "raw_q = next(args)", "norg_flag = next(args)", "query = raw_q.strip().lower()", "norg = (norg_flag == '1')", "exts = ('.md', '.norg') if norg else ('.md',)", "vaults = json.loads(vaults_raw)", "all_reals = [os.path.realpath(v['dir']) for v in vaults]", "items = list()", "for v in vaults:", "    v_idx = v['index']", "    v_name = v['name']", "    v_dir = v['dir']", "    if not os.path.isdir(v_dir): continue", "    v_real = os.path.realpath(v_dir)", "    excluded = set(r for r in all_reals if r != v_real)", "    for r, dirs, files in os.walk(v_dir):", "        dirs[:] = sorted([d for d in dirs if not d.startswith('.') and os.path.realpath(os.path.join(r, d)) not in excluded], key=lambda x: x.lower())", "        for fn in sorted(files, key=lambda x: x.lower()):", "            if fn.startswith('.') or not fn.lower().endswith(exts): continue", "            full = os.path.join(r, fn)", "            rel = os.path.relpath(full, v_dir).replace(chr(92), '/')", "            disp = fn[:-5] if fn.lower().endswith('.norg') else fn[:-3]", "            matched = query in disp.lower() or query in rel.lower()", "            if not matched:", "                try:", "                    with open(full, 'r', encoding='utf-8', errors='ignore') as f:", "                        matched = query in f.read().lower()", "                except Exception:", "                    pass", "            if matched:", "                items.append({'nodeType': 'item', 'vaultIndex': v_idx, 'vaultBadge': v_name, 'name': disp, 'relPath': rel, 'isDir': False, 'isPinned': False, 'depth': 0, 'hasDividerAfter': False})", "print(json.dumps({'globalSearch': True, 'query': raw_q, 'items': items}, ensure_ascii=False))"].join("\n");
        treeProc.command = ["python3", "-c", pyGlobal, JSON.stringify(vaultEntries), searchQuery, settingsStore.enableNorg ? "1" : "0"];
        treeProc.running = true;
    }

    function refreshTreeForVault(vIdx) {
        if (searchQuery.trim() !== "" && settingsStore.vaults.length > 1) {
            runGlobalSearch();
            return ;
        }
        if (treeProc.running) {
            queuedScanRequest = {
                "global": false,
                "vaultIndex": vIdx
            };
            return ;
        }
        isGlobalSearchScan = false;
        scanningVaultIndex = vIdx;
        var targetDir = settingsStore.resolvePath(settingsStore.vaults[vIdx].path);
        var pyScript = ["import os, sys, json, re", "_, root_dir, raw_q, norg_flag, vaults_json, idx_str = sys.argv[:6]", "q = raw_q.strip().lower()", "norg = (norg_flag == '1')", "os.makedirs(root_dir, exist_ok=True)", "root_real = os.path.realpath(root_dir)", "excluded = {os.path.realpath(v) for v in json.loads(vaults_json) if os.path.realpath(v) != root_real}", "exts = ('.md', '.norg') if norg else ('.md',)", "tag_pat = re.compile(r'(?:^|\\s)#([\\w-]+)', re.UNICODE)", "tags_found, entries = set(), []", "def extract_tags(txt):", "    in_blk = False", "    for ln in txt.splitlines():", "        s = ln.strip()", "        if s.startswith(chr(96) * 3) or (norg and (s.startswith('@code') or s == '@end')):", "            in_blk = not in_blk", "            continue", "        if not in_blk:", "            for t in tag_pat.findall(ln):", "                tags_found.add(t.lower())", "def scan_dir(cur, lvl):", "    try:", "        names = sorted(os.listdir(cur), key=lambda x: (not os.path.isdir(os.path.join(cur, x)), x.lower()))", "    except Exception:", "        return", "    for nm in names:", "        if nm.startswith('.'): continue", "        fp = os.path.join(cur, nm)", "        rp = os.path.relpath(fp, root_dir).replace(chr(92), '/')", "        if os.path.isdir(fp):", "            if os.path.realpath(fp) in excluded: continue", "            if not q: entries.append({'name': nm, 'relPath': rp, 'isDir': True, 'depth': lvl})", "            scan_dir(fp, lvl + 1)", "        elif nm.lower().endswith(exts):", "            title = nm[:-5] if nm.lower().endswith('.norg') else nm[:-3]", "            body = ''", "            try:", "                with open(fp, 'r', encoding='utf-8', errors='ignore') as fh:", "                    body = fh.read()", "                extract_tags(body)", "            except Exception:", "                pass", "            if q and (q not in title.lower() and q not in rp.lower() and q not in body.lower()): continue", "            entries.append({'name': title, 'relPath': rp, 'isDir': False, 'depth': 0 if q else lvl})", "scan_dir(root_dir, 0)", "tags_list = [{'tag': '#' + t} for t in sorted(tags_found)]", "print(json.dumps({'vaultIndex': int(idx_str), 'query': raw_q, 'items': entries, 'tags': tags_list}, ensure_ascii=False))"].join("\n");
        treeProc.command = ["python3", "-c", pyScript, targetDir, searchQuery, settingsStore.enableNorg ? "1" : "0", JSON.stringify(settingsStore.allResolvedVaultDirs), String(vIdx)];
        treeProc.running = true;
    }

    function refreshTree() {
        refreshTreeForVault(settingsStore.activeVaultIndex);
    }

    function refreshBacklinks() {
        var curRel = noteIO.currentRelPath;
        if (!curRel) {
            queuedBacklinksRelPath = "";
            backlinksModel = new Array();
            return ;
        }
        if (backlinksProc.running) {
            queuedBacklinksRelPath = curRel;
            return ;
        }
        var pyBacklinks = ["import os, sys, json, re", "args = iter(sys.argv)", "next(args)", "vault = next(args)", "cur_rel = next(args)", "norg_flag = next(args)", "all_vaults_raw = next(args)", "norg = (norg_flag == '1')", "vault_real = os.path.realpath(vault)", "excluded_roots = set()", "try:", "    for v in json.loads(all_vaults_raw):", "        vr = os.path.realpath(v)", "        if vr != vault_real:", "            excluded_roots.add(vr)", "except Exception:", "    pass", "exts = ('.md', '.norg') if norg else ('.md',)", "def strip_ext(p):", "    return p[:-5] if p.lower().endswith('.norg') else (p[:-3] if p.lower().endswith('.md') else p)", "cur_clean = strip_ext(cur_rel).lower()", "cur_base = os.path.basename(cur_clean)", "bs = chr(92)", "wiki_re = re.compile(bs + '[' + bs + '[([^' + bs + ']]+)' + bs + ']' + bs + ']')", "norg_re = re.compile(bs + '{:([^:}]+):' + bs + '}')", "res = list()", "for r, dirs, files in os.walk(vault):", "    dirs[:] = [d for d in dirs if not d.startswith('.') and os.path.realpath(os.path.join(r, d)) not in excluded_roots]", "    for fn in sorted(files):", "        if not fn.lower().endswith(exts): continue", "        full = os.path.join(r, fn)", "        rel = os.path.relpath(full, vault).replace(chr(92), '/')", "        if rel == cur_rel: continue", "        try:", "            with open(full, 'r', encoding='utf-8', errors='ignore') as f:", "                txt = f.read()", "        except Exception:", "            continue", "        matched = False", "        for m in wiki_re.finditer(txt):", "            t = strip_ext(m.group(1).split('|').pop(0).strip()).lower()", "            if t == cur_clean or ('/' not in t and t == cur_base):", "                matched = True; break", "        if not matched and norg:", "            for m in norg_re.finditer(txt):", "                raw_t = m.group(1).strip()", "                if raw_t.startswith('$/'): raw_t = raw_t[2:]", "                t = strip_ext(raw_t).lower()", "                if t == cur_clean or ('/' not in t and t == cur_base):", "                    matched = True; break", "        if matched:", "            res.append({'name': os.path.basename(strip_ext(rel)), 'relPath': rel})", "print(json.dumps({'relPath': cur_rel, 'items': res}, ensure_ascii=False))"].join("\n");
        backlinksProc.command = ["python3", "-c", pyBacklinks, settingsStore.resolvedVaultDir, curRel, settingsStore.enableNorg ? "1" : "0", JSON.stringify(settingsStore.allResolvedVaultDirs)];
        backlinksProc.running = true;
    }

    visible: false

    Process {
        id: treeProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const payload = JSON.parse(this.text);
                    if (payload && payload.query !== undefined && payload.query !== treeEngine.searchQuery)
                        return ;

                    const rows = Array.isArray(payload) ? payload : (payload.items || []);
                    if (payload && payload.globalSearch === true) {
                        treeEngine.globalSearchResults = rows;
                        return ;
                    }
                    const vIdx = (payload && payload.vaultIndex !== undefined) ? Number(payload.vaultIndex) : treeEngine.scanningVaultIndex;
                    const treesCopy = Object.assign({
                    }, treeEngine.vaultTreesCache);
                    treesCopy[String(vIdx)] = rows;
                    treeEngine.vaultTreesCache = treesCopy;
                    if (Array.isArray(payload.tags)) {
                        const tagsCopy = Object.assign({
                        }, treeEngine.vaultTagsCache);
                        tagsCopy[String(vIdx)] = payload.tags;
                        treeEngine.vaultTagsCache = tagsCopy;
                    }
                    if (vIdx !== settingsStore.activeVaultIndex)
                        return ;

                    treeEngine.tagsModel = treeEngine.vaultTagsCache[String(vIdx)] || [];
                    treeEngine.treeModel = rows;
                    if (!treeEngine.initialTreeApplied) {
                        treeEngine.initialTreeApplied = true;
                        settingsStore.ensureVaultExpanded(vIdx);
                        let openPath = treeEngine.pendingNoteAfterSwitch || noteIO.currentRelPath || settingsStore.savedLastNote;
                        treeEngine.pendingNoteAfterSwitch = "";
                        const exists = rows.some(function(entry) {
                            return !entry.isDir && entry.relPath === openPath;
                        });
                        if (!exists) {
                            const firstFile = rows.find(function(entry) {
                                return !entry.isDir;
                            });
                            openPath = firstFile ? firstFile.relPath : "";
                        }
                        treeEngine.applyFolderStateForNote(openPath);
                        if (openPath !== "" && noteIO.currentRelPath !== openPath) {
                            noteIO.loadNote(openPath);
                        } else if (openPath !== "") {
                            treeEngine.syncTreeToNote(openPath);
                        } else {
                            noteIO.currentRelPath = "";
                            noteIO.currentTitle = "";
                            noteIO.currentContent = "";
                            noteIO.isDirty = false;
                            treeEngine.backlinksModel = [];
                        }
                    } else if (noteIO.currentRelPath !== "" && treeEngine.searchQuery.trim() === "") {
                        treeEngine.syncTreeToNote(noteIO.currentRelPath);
                    } else if (treeEngine.pendingRestoreTreeIndex >= 0) {
                        const restoreIdx = treeEngine.pendingRestoreTreeIndex;
                        treeEngine.pendingRestoreTreeIndex = -1;
                        Qt.callLater(function() {
                            var list = treeEngine.visibleTreeModel || [];
                            if (list.length > 0) {
                                const clamped = Math.max(0, Math.min(list.length - 1, restoreIdx));
                                treeEngine.programmaticTreeSync = true;
                                treeEngine.treeSynced(clamped);
                                treeEngine.programmaticTreeSync = false;
                            }
                        });
                    }
                } catch (err) {
                    console.warn("DankNotes tree parse error:", err, this.text);
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                if (this.text && this.text.trim() !== "")
                    console.warn("DankNotes treeProc stderr:", this.text);

            }
        }

    }

    Connections {
        function onRunningChanged() {
            if (!treeProc.running && treeEngine.queuedScanRequest !== null) {
                const nextReq = treeEngine.queuedScanRequest;
                treeEngine.queuedScanRequest = null;
                if (nextReq.global)
                    treeEngine.runGlobalSearch();
                else
                    treeEngine.refreshTreeForVault(nextReq.vaultIndex);
            }
        }

        target: treeProc
    }

    Process {
        id: backlinksProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(this.text);
                    if (parsed && parsed.relPath === noteIO.currentRelPath && Array.isArray(parsed.items))
                        treeEngine.backlinksModel = parsed.items;

                } catch (e) {
                }
            }
        }

    }

    Connections {
        function onRunningChanged() {
            if (!backlinksProc.running && treeEngine.queuedBacklinksRelPath !== "") {
                const nextRel = treeEngine.queuedBacklinksRelPath;
                treeEngine.queuedBacklinksRelPath = "";
                if (nextRel === noteIO.currentRelPath)
                    treeEngine.refreshBacklinks();

            }
        }

        target: backlinksProc
    }

}

import QtQuick
import Quickshell
import Quickshell.Io

Item {
    // function syncNiriRules() {
    //     var pyNiri = ["import os, re, sys", "cfg = os.path.expanduser('~/.config/niri/config.kdl')", "if not os.path.isfile(cfg): sys.exit(0)", "w = int(sys.argv[1])", "h = int(sys.argv[2])", "block = f'''// BEGIN DankNotes", "window-rule {{", "    match title=\"^DankNotes-Left$\"", "    open-floating true", "    default-floating-position x=16 y=16 relative-to=\"top-left\"", "    default-column-width {{ fixed {w}; }}", "    default-window-height {{ fixed {h}; }}", "    geometry-corner-radius 12", "    clip-to-geometry true", "}}", "window-rule {{", "    match title=\"^DankNotes-Right$\"", "    open-floating true", "    default-floating-position x=16 y=16 relative-to=\"top-right\"", "    default-column-width {{ fixed {w}; }}", "    default-window-height {{ fixed {h}; }}", "    geometry-corner-radius 12", "    clip-to-geometry true", "}}", "// END DankNotes'''", "with open(cfg, 'r', encoding='utf-8') as f: txt = f.read()", "pat = re.compile(r'// BEGIN DankNotes.*?// END DankNotes', re.S)", "if pat.search(txt):", "    new_txt = pat.sub(block, txt, count=1)", "else:", "    new_txt = txt.rstrip() + '\\n\\n' + block + '\\n'", "if new_txt != txt:", "    with open(cfg, 'w', encoding='utf-8') as f: f.write(new_txt)"].join("\n");
    //     niriSyncProc.command = ["python3", "-c", pyNiri, String(panelWidth), String(panelHeight)];
    //     niriSyncProc.running = true;
    // }

    id: backend

    required property var pluginRoot
    property var localOverrides: ({
    })
    readonly property string defaultCustomScripts: ['В буфер (wl-copy) | wl-copy < "$FILE"', 'Открыть в Nvim | foot nvim "$FILE"', 'Git Sync | git -C "$VAULT" add -A && git -C "$VAULT" commit -m "notes sync"'].join("\n")
    readonly property string vaultPath: getSetting("vaultPath", "~/Notes")
    readonly property string panelSide: getSetting("openOnLeft", false) === true ? "left" : "right"
    readonly property bool windowMode: getSetting("windowMode", false) === true
    readonly property bool saveOnClose: getSetting("saveOnClose", true) === true
    readonly property bool enableNorg: getSetting("enableNorg", false) === true
    readonly property bool startInPreview: getSetting("startInPreview", false) === true
    readonly property bool savedLastPreviewMode: getSetting("lastPreviewMode", false) === true
    readonly property int panelWidth: {
        var v = parseInt(getSetting("panelWidth", 760));
        return (!isNaN(v) && v >= 460 && v <= 1600) ? v : 760;
    }
    readonly property int sidebarWidth: {
        var v = parseInt(getSetting("sidebarWidth", 165));
        return (!isNaN(v) && v >= 60 && v <= 450) ? v : 165;
    }
    readonly property string noteNameTemplate: getSetting("noteNameTemplate", "Заметка_%Y-%m-%d_%H-%M-%S")
    readonly property string savedLastNote: getSetting("lastNote", "")
    readonly property string rawCustomScripts: getSetting("customScripts", defaultCustomScripts)
    readonly property string resolvedVaultDir: {
        var home = Quickshell.env("HOME") || "/tmp";
        if (vaultPath === "~")
            return home;

        if (vaultPath.startsWith("~/"))
            return home + "/" + vaultPath.slice(2);

        return vaultPath;
    }
    readonly property var parsedCustomScripts: {
        var lines = rawCustomScripts.split("\n");
        var res = new Array();
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim();
            if (!line || line.startsWith("#"))
                continue;

            var idx = line.indexOf("|");
            if (idx > 0) {
                var label = line.slice(0, idx).trim();
                var cmd = line.slice(idx + 1).trim();
                if (label && cmd)
                    res.push({
                    "label": label,
                    "cmd": cmd
                });

            }
        }
        return res;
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
    property var treeModel: new Array()
    property var tagsModel: new Array()
    property var backlinksModel: new Array()
    property var collapsedDirs: ({
    })
    property string searchQuery: ""
    property bool initialTreeApplied: false
    property bool programmaticTreeSync: false
    property string selectedDir: ""
    property string currentRelPath: ""
    property string currentTitle: ""
    property string currentContent: ""
    property bool isDirty: false
    property var navHistory: new Array()
    property bool isNavigatingBack: false
    property bool confirmDeleteVisible: false
    property string confirmDeleteType: ""
    property string confirmDeleteTarget: ""
    property bool renameVisible: false
    property string renameType: ""
    property string renameOldPath: ""
    property string renamePendingPath: ""
    property bool moveVisible: false
    property string moveType: ""
    property string moveOldPath: ""
    readonly property int lineCount: currentContent === "" ? 1 : currentContent.split("\n").length
    readonly property int charCount: currentContent.length
    readonly property var visibleTreeModel: {
        if (!Array.isArray(treeModel))
            return new Array();

        if (searchQuery.trim() !== "")
            return treeModel;

        var res = new Array();
        var collapsedPrefixes = new Array();
        for (var k in collapsedDirs) {
            if (collapsedDirs[k])
                collapsedPrefixes.push(k + "/");

        }
        for (var i = 0; i < treeModel.length; i++) {
            var item = treeModel[i];
            var hidden = false;
            for (var j = 0; j < collapsedPrefixes.length; j++) {
                if (item.relPath.startsWith(collapsedPrefixes[j])) {
                    hidden = true;
                    break;
                }
            }
            if (!hidden)
                res.push(item);

        }
        return res;
    }
    readonly property bool hasAnyExpandedDir: {
        if (!Array.isArray(treeModel))
            return false;

        for (var i = 0; i < treeModel.length; i++) {
            if (treeModel[i].isDir && !collapsedDirs[treeModel[i].relPath])
                return true;

        }
        return false;
    }
    readonly property int panelHeight: {
        var v = parseInt(getSetting("panelHeight", 720));
        return (!isNaN(v) && v >= 380 && v <= 1600) ? v : 720;
    }

    signal noteLoaded(string relPath)
    signal noteCreated(string relPath)
    signal treeSynced(int index)
    signal renameRequested(string initialText, int selectStart)

    function syncNiriRules(customW, customH) {
        var w = customW || panelWidth;
        var h = customH || panelHeight;
        var pyNiri = ["import os, re, sys", "cfg = os.path.expanduser('~/.config/niri/config.kdl')", "if not os.path.isfile(cfg): sys.exit(0)", "w = int(sys.argv[1])", "h = int(sys.argv[2])", "block = f'''// BEGIN DankNotes", "window-rule {{", "    match title=\"^DankNotes-Left$\"", "    open-floating true", "    default-floating-position x=16 y=16 relative-to=\"top-left\"", "    default-column-width {{ fixed {w}; }}", "    default-window-height {{ fixed {h}; }}", "    geometry-corner-radius 12", "    clip-to-geometry true", "}}", "window-rule {{", "    match title=\"^DankNotes-Right$\"", "    open-floating true", "    default-floating-position x=16 y=16 relative-to=\"top-right\"", "    default-column-width {{ fixed {w}; }}", "    default-window-height {{ fixed {h}; }}", "    geometry-corner-radius 12", "    clip-to-geometry true", "}}", "// END DankNotes'''", "with open(cfg, 'r', encoding='utf-8') as f: txt = f.read()", "pat = re.compile(r'// BEGIN DankNotes.*?// END DankNotes', re.S)", "if pat.search(txt):", "    new_txt = pat.sub(block, txt, count=1)", "else:", "    new_txt = txt.rstrip() + '\\n\\n' + block + '\\n'", "if new_txt != txt:", "    with open(cfg, 'w', encoding='utf-8') as f: f.write(new_txt)"].join("\n");
        Quickshell.execDetached(["python3", "-c", pyNiri, String(w), String(h)]);
    }

    function getSetting(key, fallback) {
        if (localOverrides.hasOwnProperty(key))
            return localOverrides[key];

        if (pluginRoot && pluginRoot.pluginData && pluginRoot.pluginData[key] !== undefined)
            return pluginRoot.pluginData[key];

        return fallback;
    }

    function updateSetting(key, val) {
        var next = ({
        });
        for (var k in localOverrides) {
            next[k] = localOverrides[k];
        }
        next[key] = val;
        localOverrides = next;
        if (pluginRoot && pluginRoot.pluginService && typeof pluginRoot.pluginService.savePluginData === "function")
            pluginRoot.pluginService.savePluginData("dankNotes", key, val);

        if (key === "windowMode" || key === "panelWidth" || key === "openOnLeft")
            syncNiriRules();

        if (key === "windowMode" || key === "panelWidth" || key === "panelHeight" || key === "openOnLeft")
            syncNiriRules();

    }

    function flushOnClose() {
        autosaveTimer.stop();
        if (saveOnClose && currentRelPath !== "" && isDirty)
            Quickshell.execDetached(["sh", "-c", 'VAULT="$1"; FILE="$VAULT/$2"; mkdir -p "$(dirname "$FILE")" && printf "%s" "$3" > "$FILE"', "sh", resolvedVaultDir, currentRelPath, currentContent]);

    }

    function markDirty(newText) {
        if (newText !== currentContent) {
            currentContent = newText;
            isDirty = true;
            autosaveTimer.restart();
        }
    }

    function stripNoteExt(pathStr) {
        if (!pathStr)
            return "";

        return pathStr.replace(new RegExp("\\.(md|norg)$", "i"), "");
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
        collapsedDirs = nextCollapsed;
    }

    function syncTreeToNote(relPath) {
        if (!relPath)
            return ;

        if (relPath.indexOf("/") !== -1) {
            var parts = relPath.split("/");
            var acc = "";
            var nextCollapsed = Object.assign({
            }, collapsedDirs);
            var changed = false;
            for (var i = 0; i < parts.length - 1; i++) {
                acc = acc ? (acc + "/" + parts[i]) : parts[i];
                if (nextCollapsed[acc]) {
                    delete nextCollapsed[acc];
                    changed = true;
                }
            }
            if (changed)
                collapsedDirs = nextCollapsed;

            selectedDir = acc;
        } else {
            selectedDir = "";
        }
        Qt.callLater(function() {
            var list = visibleTreeModel;
            for (var j = 0; j < list.length; j++) {
                if (!list[j].isDir && list[j].relPath === relPath) {
                    programmaticTreeSync = true;
                    treeSynced(j);
                    programmaticTreeSync = false;
                    break;
                }
            }
        });
    }

    function pushHistory(fromPath) {
        if (!fromPath || isNavigatingBack) {
            isNavigatingBack = false;
            return ;
        }
        var next = navHistory.slice();
        if (next.length === 0 || next[next.length - 1] !== fromPath) {
            next.push(fromPath);
            if (next.length > 30)
                next.shift();

            navHistory = next;
        }
    }

    function goBack() {
        if (navHistory.length === 0)
            return ;

        var next = navHistory.slice();
        var prevPath = next.pop();
        navHistory = next;
        isNavigatingBack = true;
        loadNote(prevPath);
    }

    function toggleDirCollapse(dirRelPath) {
        var next = Object.assign({
        }, collapsedDirs);
        if (next[dirRelPath])
            delete next[dirRelPath];
        else
            next[dirRelPath] = true;
        collapsedDirs = next;
    }

    function toggleCollapseAllDirs() {
        if (hasAnyExpandedDir) {
            var next = ({
            });
            for (var i = 0; i < treeModel.length; i++) {
                if (treeModel[i].isDir)
                    next[treeModel[i].relPath] = true;

            }
            collapsedDirs = next;
        } else {
            collapsedDirs = ({
            });
        }
    }

    function resolveTargetWithDir(name) {
        var clean = name.trim();
        if (!clean)
            return "";

        if (selectedDir !== "" && !clean.startsWith("/"))
            return selectedDir + "/" + clean;

        return clean.replace(new RegExp("^/+"), "");
    }

    function createQuickNote() {
        var now = new Date();
        var pad2 = function pad2(n) {
            return n < 10 ? ("0" + n) : String(n);
        };
        var name = noteNameTemplate.replace(new RegExp("%Y", "g"), String(now.getFullYear())).replace(new RegExp("%m", "g"), pad2(now.getMonth() + 1)).replace(new RegExp("%d", "g"), pad2(now.getDate())).replace(new RegExp("%H", "g"), pad2(now.getHours())).replace(new RegExp("%M", "g"), pad2(now.getMinutes())).replace(new RegExp("%S", "g"), pad2(now.getSeconds()));
        if (!name.trim())
            name = "Заметка_" + Qt.formatDateTime(now, "yyyy-MM-dd_HH-mm-ss");

        openOrCreateWiki(name, true);
    }

    function prepareRename(treeItem) {
        var initTxt = "";
        if (treeItem && treeItem.isDir) {
            renameType = "folder";
            renameOldPath = treeItem.relPath;
            initTxt = treeItem.relPath;
        } else if (currentRelPath !== "") {
            if (isDirty)
                saveCurrentNote();

            renameType = "note";
            renameOldPath = currentRelPath;
            initTxt = stripNoteExt(currentRelPath);
        } else {
            return ;
        }
        confirmDeleteVisible = false;
        moveVisible = false;
        renameVisible = true;
        var slash = initTxt.lastIndexOf("/");
        renameRequested(initTxt, slash + 1);
    }

    function prepareMove(treeItem) {
        if (treeItem && treeItem.isDir) {
            moveType = "folder";
            moveOldPath = treeItem.relPath;
        } else if (currentRelPath !== "") {
            if (isDirty)
                saveCurrentNote();

            moveType = "note";
            moveOldPath = currentRelPath;
        } else {
            return ;
        }
        confirmDeleteVisible = false;
        renameVisible = false;
        moveVisible = true;
    }

    function executeMoveToDir(targetDir) {
        var cleanDir = targetDir.trim().replace(new RegExp("^/+|/+$", "g"), "");
        var baseName = moveOldPath.split("/").pop();
        var nextPath = cleanDir !== "" ? (cleanDir + "/" + baseName) : baseName;
        moveVisible = false;
        if (!moveOldPath || nextPath === moveOldPath)
            return ;

        if (moveType === "folder" && (nextPath === moveOldPath || nextPath.startsWith(moveOldPath + "/")))
            return ;

        renameType = moveType;
        renameOldPath = moveOldPath;
        renamePendingPath = nextPath;
        renameProc.command = ["sh", "-c", 'VAULT="$1"; OLD="$VAULT/$2"; NEW="$VAULT/$3"; mkdir -p "$(dirname "$NEW")" && mv -n "$OLD" "$NEW"', "sh", resolvedVaultDir, moveOldPath, nextPath];
        renameProc.running = true;
    }

    function executeRename(rawInput) {
        var bs = String.fromCharCode(92);
        var leadSlashRe = new RegExp("^/+");
        var extRe = new RegExp(bs + ".(md|norg)$", "i");
        var nextPath = rawInput.trim().replace(leadSlashRe, "");
        if (!nextPath || nextPath === renameOldPath || nextPath === stripNoteExt(renameOldPath)) {
            renameVisible = false;
            return ;
        }
        if (renameType === "note" && !extRe.test(nextPath)) {
            var extMatch = renameOldPath.match(extRe);
            nextPath += extMatch ? extMatch.at(0) : (enableNorg ? ".norg" : ".md");
        }
        renamePendingPath = nextPath;
        renameProc.command = ["sh", "-c", 'VAULT="$1"; OLD="$VAULT/$2"; NEW="$VAULT/$3"; mkdir -p "$(dirname "$NEW")" && mv -n "$OLD" "$NEW"', "sh", resolvedVaultDir, renameOldPath, nextPath];
        renameProc.running = true;
    }

    function runCustomScript(scriptCmd) {
        if (isDirty)
            saveCurrentNote();

        var fullFile = currentRelPath ? (resolvedVaultDir + "/" + currentRelPath) : "";
        customProc.command = ["sh", "-c", 'export VAULT="$1"; export REL_PATH="$2"; export FILE="$3"; ' + scriptCmd, "sh", resolvedVaultDir, currentRelPath, fullFile];
        customProc.running = true;
    }

    function refreshTree() {
        var pyTree = ["import os, sys, json", "args = iter(sys.argv)", "next(args)", "vault = next(args)", "raw_q = next(args)", "norg_flag = next(args)", "query = raw_q.strip().lower()", "norg = (norg_flag == '1')", "os.makedirs(vault, exist_ok=True)", "exts = ('.md', '.norg') if norg else ('.md',)", "items = list()", "def walk(cur, depth):", "    try:", "        entries = sorted(os.listdir(cur), key=lambda x: (not os.path.isdir(os.path.join(cur, x)), x.lower()))", "    except Exception:", "        return", "    for e in entries:", "        if e.startswith('.'): continue", "        full = os.path.join(cur, e)", "        rel = os.path.relpath(full, vault).replace(chr(92), '/')", "        if os.path.isdir(full):", "            if not query:", "                items.append({'name': e, 'relPath': rel, 'isDir': True, 'depth': depth})", "            walk(full, depth + 1)", "        elif e.lower().endswith(exts):", "            disp = e[:-5] if e.lower().endswith('.norg') else e[:-3]", "            if query:", "                matched = query in disp.lower() or query in rel.lower()", "                if not matched:", "                    try:", "                        with open(full, 'r', encoding='utf-8', errors='ignore') as f:", "                            matched = query in f.read().lower()", "                    except Exception:", "                        pass", "                if not matched: continue", "            items.append({'name': disp, 'relPath': rel, 'isDir': False, 'depth': 0 if query else depth})", "walk(vault, 0)", "print(json.dumps({'items': items, 'tags': list()}, ensure_ascii=False))"].join("\n");
        treeProc.command = ["python3", "-c", pyTree, resolvedVaultDir, searchQuery, enableNorg ? "1" : "0"];
        treeProc.running = true;
    }

    function loadNote(relPath) {
        if (!relPath)
            return ;

        if (currentRelPath !== "" && currentRelPath !== relPath)
            pushHistory(currentRelPath);

        if (isDirty && saveOnClose)
            saveCurrentNote();

        var pyRead = ["import os, sys, json", "args = iter(sys.argv)", "next(args)", "vault = next(args)", "rel = next(args)", "full = os.path.join(vault, rel)", "content = ''", "if os.path.isfile(full):", "    with open(full, 'r', encoding='utf-8', errors='replace') as f:", "        content = f.read()", "base = os.path.basename(rel)", "title = base[:-5] if base.lower().endswith('.norg') else (base[:-3] if base.lower().endswith('.md') else base)", "print(json.dumps({'relPath': rel, 'title': title, 'content': content}, ensure_ascii=False))"].join("\n");
        readProc.command = ["python3", "-c", pyRead, resolvedVaultDir, relPath];
        readProc.running = true;
    }

    function saveCurrentNote() {
        if (!currentRelPath)
            return ;

        autosaveTimer.stop();
        writeProc.command = ["sh", "-c", 'VAULT="$1"; FILE="$VAULT/$2"; mkdir -p "$(dirname "$FILE")" && printf "%s" "$3" > "$FILE"', "sh", resolvedVaultDir, currentRelPath, currentContent];
        writeProc.running = true;
    }

    function openOrCreateWiki(name, useSelectedDir) {
        var cleanName = name.trim();
        var urlRe = new RegExp("^https?://", "i");
        if (urlRe.test(cleanName)) {
            Qt.openUrlExternally(cleanName);
            return ;
        }
        var leadSlashRe = new RegExp("^/+");
        var target = useSelectedDir ? resolveTargetWithDir(cleanName) : cleanName.replace(leadSlashRe, "");
        if (!target)
            return ;

        if (currentRelPath !== "")
            pushHistory(currentRelPath);

        if (isDirty && saveOnClose)
            saveCurrentNote();

        if (selectedDir && collapsedDirs[selectedDir])
            toggleDirCollapse(selectedDir);

        var pyCreate = ["import os, sys, json", "args = iter(sys.argv)", "next(args)", "vault = next(args)", "target = next(args)", "norg_flag = next(args)", "norg = (norg_flag == '1')", "os.makedirs(vault, exist_ok=True)", "exts = ('.norg', '.md') if norg else ('.md',)", "def resolve_path():", "    low = target.lower()", "    if low.endswith('.md') or low.endswith('.norg'):", "        p = os.path.join(vault, target)", "        if os.path.isfile(p): return target", "    for ext in exts:", "        cand = os.path.join(vault, target + ext)", "        if os.path.isfile(cand): return target + ext", "    if '/' not in target:", "        want = target.lower()", "        for r, dirs, files in os.walk(vault):", "            dirs[:] = [d for d in dirs if not d.startswith('.')]", "            for fn in files:", "                fn_low = fn.lower()", "                if fn_low in (want + '.norg', want + '.md') or fn_low == want:", "                    return os.path.relpath(os.path.join(r, fn), vault).replace(chr(92), '/')", "    if low.endswith('.md') or low.endswith('.norg'): return target", "    return target + '.md'", "rel = resolve_path()", "full = os.path.join(vault, rel)", "os.makedirs(os.path.dirname(full), exist_ok=True)", "base = os.path.basename(rel)", "title = base[:-5] if base.lower().endswith('.norg') else (base[:-3] if base.lower().endswith('.md') else base)", "if not os.path.exists(full):", "    init_txt = ('* ' + title + chr(10) + '---' + chr(10)) if rel.lower().endswith('.norg') else ('# ' + title + chr(10) + '---' + chr(10))", "    with open(full, 'w', encoding='utf-8') as f: f.write(init_txt)", "with open(full, 'r', encoding='utf-8', errors='replace') as f: content = f.read()", "print(json.dumps({'relPath': rel, 'title': title, 'content': content}, ensure_ascii=False))"].join("\n");
        createProc.command = ["python3", "-c", pyCreate, resolvedVaultDir, target, enableNorg ? "1" : "0"];
        createProc.running = true;
    }

    function createFolder(dirName) {
        var target = resolveTargetWithDir(dirName);
        if (!target)
            return ;

        if (selectedDir && collapsedDirs[selectedDir])
            toggleDirCollapse(selectedDir);

        mkdirProc.command = ["mkdir", "-p", resolvedVaultDir + "/" + target];
        mkdirProc.running = true;
    }

    function askDeleteNote() {
        if (!currentRelPath)
            return ;

        renameVisible = false;
        moveVisible = false;
        confirmDeleteType = "note";
        confirmDeleteTarget = currentRelPath;
        confirmDeleteVisible = true;
    }

    function askDeleteFolder() {
        if (!selectedDir)
            return ;

        renameVisible = false;
        moveVisible = false;
        confirmDeleteType = "folder";
        confirmDeleteTarget = selectedDir;
        confirmDeleteVisible = true;
    }

    function executeConfirmedDelete() {
        var target = confirmDeleteTarget;
        var kind = confirmDeleteType;
        confirmDeleteVisible = false;
        confirmDeleteTarget = "";
        confirmDeleteType = "";
        if (!target)
            return ;

        if (kind === "note") {
            currentRelPath = "";
            currentTitle = "";
            currentContent = "";
        } else if (kind === "folder") {
            if (currentRelPath === target || currentRelPath.startsWith(target + "/")) {
                currentRelPath = "";
                currentTitle = "";
                currentContent = "";
            }
            if (selectedDir === target || selectedDir.startsWith(target + "/"))
                selectedDir = "";

        }
        deleteProc.command = ["rm", "-rf", resolvedVaultDir + "/" + target];
        deleteProc.running = true;
    }

    function refreshBacklinks() {
        if (!currentRelPath) {
            backlinksModel = new Array();
            return ;
        }
        var pyBacklinks = ["import os, sys, json, re", "args = iter(sys.argv)", "next(args)", "vault = next(args)", "cur_rel = next(args)", "norg_flag = next(args)", "norg = (norg_flag == '1')", "exts = ('.md', '.norg') if norg else ('.md',)", "def strip_ext(p):", "    return p[:-5] if p.lower().endswith('.norg') else (p[:-3] if p.lower().endswith('.md') else p)", "cur_clean = strip_ext(cur_rel).lower()", "cur_base = os.path.basename(cur_clean)", "bs = chr(92)", "wiki_re = re.compile(bs + '[' + bs + '[([^' + bs + ']]+)' + bs + ']' + bs + ']')", "norg_re = re.compile(bs + '{:([^:}]+):' + bs + '}')", "res = list()", "for r, dirs, files in os.walk(vault):", "    dirs[:] = [d for d in dirs if not d.startswith('.')]", "    for fn in sorted(files):", "        if not fn.lower().endswith(exts): continue", "        full = os.path.join(r, fn)", "        rel = os.path.relpath(full, vault).replace(chr(92), '/')", "        if rel == cur_rel: continue", "        try:", "            with open(full, 'r', encoding='utf-8', errors='ignore') as f:", "                txt = f.read()", "        except Exception:", "            continue", "        matched = False", "        for m in wiki_re.finditer(txt):", "            t = strip_ext(m.group(1).split('|').pop(0).strip()).lower()", "            if t == cur_clean or ('/' not in t and t == cur_base):", "                matched = True; break", "        if not matched and norg:", "            for m in norg_re.finditer(txt):", "                raw_t = m.group(1).strip()", "                if raw_t.startswith('$/'): raw_t = raw_t[2:]", "                t = strip_ext(raw_t).lower()", "                if t == cur_clean or ('/' not in t and t == cur_base):", "                    matched = True; break", "        if matched:", "            res.append({'name': os.path.basename(strip_ext(rel)), 'relPath': rel})", "print(json.dumps(res, ensure_ascii=False))"].join("\n");
        backlinksProc.command = ["python3", "-c", pyBacklinks, resolvedVaultDir, currentRelPath, enableNorg ? "1" : "0"];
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
                    if (Array.isArray(parsed.tags))
                        backend.tagsModel = parsed.tags;

                    backend.treeModel = items;
                    if (!backend.initialTreeApplied) {
                        backend.initialTreeApplied = true;
                        var targetNote = backend.currentRelPath || backend.savedLastNote;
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
                        backend.applyFolderStateForNote(targetNote);
                        if (targetNote !== "" && backend.currentRelPath !== targetNote)
                            backend.loadNote(targetNote);
                        else if (targetNote !== "")
                            backend.syncTreeToNote(targetNote);
                    } else if (backend.currentRelPath !== "") {
                        backend.syncTreeToNote(backend.currentRelPath);
                    }
                } catch (e) {
                }
            }
        }

    }

    Process {
        id: readProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text);
                    if (data && data.relPath) {
                        backend.currentRelPath = data.relPath;
                        backend.currentTitle = data.title;
                        backend.currentContent = data.content;
                        backend.isDirty = false;
                        backend.updateSetting("lastNote", data.relPath);
                        backend.syncTreeToNote(data.relPath);
                        backend.refreshBacklinks();
                        backend.noteLoaded(data.relPath);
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
                        backend.backlinksModel = parsed;

                } catch (e) {
                }
            }
        }

    }

    Process {
        id: writeProc

        onExited: backend.isDirty = false
    }

    Process {
        id: createProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text);
                    if (data && data.relPath) {
                        backend.currentRelPath = data.relPath;
                        backend.currentTitle = data.title;
                        backend.currentContent = data.content;
                        backend.isDirty = false;
                        backend.updateSetting("lastNote", data.relPath);
                        backend.syncTreeToNote(data.relPath);
                        backend.refreshTree();
                        backend.refreshBacklinks();
                        backend.noteCreated(data.relPath);
                    }
                } catch (e) {
                }
            }
        }

    }

    Process {
        id: mkdirProc

        onExited: backend.refreshTree()
    }

    Process {
        id: deleteProc

        onExited: backend.refreshTree()
    }

    Process {
        id: renameProc

        onExited: function(exitCode) {
            if (exitCode === 0) {
                var cleanNew = backend.renamePendingPath;
                if (backend.renameType === "note") {
                    backend.currentRelPath = cleanNew;
                    backend.currentTitle = backend.stripNoteExt(cleanNew.split("/").pop());
                    backend.updateSetting("lastNote", cleanNew);
                } else if (backend.renameType === "folder") {
                    if (backend.currentRelPath.startsWith(backend.renameOldPath + "/")) {
                        backend.currentRelPath = cleanNew + backend.currentRelPath.slice(backend.renameOldPath.length);
                        backend.updateSetting("lastNote", backend.currentRelPath);
                    }
                    backend.selectedDir = cleanNew;
                }
            }
            backend.renameVisible = false;
            backend.refreshTree();
        }
    }

    Process {
        id: customProc

        onExited: backend.refreshTree()
    }

    Process {
        id: niriSyncProc
    }

    Timer {
        id: autosaveTimer

        interval: 600
        repeat: false
        onTriggered: backend.saveCurrentNote()
    }

}

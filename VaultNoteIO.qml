import QtQuick
import Quickshell.Io
import qs.Common

Item {
    id: noteIO

    required property var settingsStore
    required property var treeEngine
    property string currentRelPath: ""
    property string currentTitle: ""
    property string currentContent: ""
    property bool isDirty: false
    property var navHistory: new Array()
    property bool isNavigatingBack: false
    property bool confirmDeleteVisible: false
    property string confirmDeleteType: ""
    property string confirmDeleteTarget: ""
    property bool confirmCreateVisible: false
    property string confirmCreateTarget: ""
    property bool confirmCreateUseSelectedDir: false
    property bool renameVisible: false
    property string renameType: ""
    property string renameOldPath: ""
    property string renamePendingPath: ""
    property bool moveVisible: false
    property string moveType: ""
    property string moveOldPath: ""
    readonly property int lineCount: currentContent === "" ? 1 : currentContent.split("\n").length
    readonly property int charCount: currentContent.length

    signal noteLoaded(string relPath)
    signal noteCreated(string relPath)
    signal renameRequested(string initialText, int selectStart)

    function reloadCurrentNoteIfClean() {
        if (currentRelPath !== "" && !isDirty)
            loadNote(currentRelPath);

    }

    function flushOnClose() {
        autosaveTimer.stop();
        if (settingsStore.saveOnClose && currentRelPath !== "" && isDirty) {
            noteFileWriter.path = settingsStore.resolvedVaultDir + "/" + currentRelPath;
            noteFileWriter.setText(currentContent);
            isDirty = false;
        }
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

    function resolveTargetWithDir(name) {
        var clean = name.trim();
        if (!clean)
            return "";

        if (treeEngine.selectedDir !== "" && !clean.startsWith("/"))
            return treeEngine.selectedDir + "/" + clean;

        return clean.replace(new RegExp("^/+"), "");
    }

    function createQuickNote() {
        var now = new Date();
        var pad2 = function pad2(n) {
            return n < 10 ? ("0" + n) : String(n);
        };
        var name = settingsStore.noteNameTemplate.replace(new RegExp("%Y", "g"), String(now.getFullYear())).replace(new RegExp("%m", "g"), pad2(now.getMonth() + 1)).replace(new RegExp("%d", "g"), pad2(now.getDate())).replace(new RegExp("%H", "g"), pad2(now.getHours())).replace(new RegExp("%M", "g"), pad2(now.getMinutes())).replace(new RegExp("%S", "g"), pad2(now.getSeconds()));
        if (!name.trim())
            name = I18n.trFor("dankNotes", "Note_") + Qt.formatDateTime(now, "yyyy-MM-dd_HH-mm-ss");

        openOrCreateWiki(name, true, true);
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
        confirmCreateVisible = false;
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
        confirmCreateVisible = false;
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
        renameProc.command = ["sh", "-c", 'VAULT="$1"; OLD="$VAULT/$2"; NEW="$VAULT/$3"; [ ! -e "$NEW" ] && mkdir -p "$(dirname "$NEW")" && mv "$OLD" "$NEW"', "sh", settingsStore.resolvedVaultDir, renameOldPath, nextPath];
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
            const extMatch = renameOldPath.match(extRe);
            nextPath += extMatch ? extMatch[0] : (settingsStore.enableNorg ? ".norg" : ".md");
        }
        renamePendingPath = nextPath;
        renameProc.command = ["sh", "-c", 'VAULT="$1"; OLD="$VAULT/$2"; NEW="$VAULT/$3"; [ ! -e "$NEW" ] && mkdir -p "$(dirname "$NEW")" && mv "$OLD" "$NEW"', "sh", settingsStore.resolvedVaultDir, renameOldPath, nextPath];
        renameProc.running = true;
    }

    function runCustomScript(scriptCmd) {
        if (isDirty)
            saveCurrentNote();

        var fullFile = currentRelPath ? (settingsStore.resolvedVaultDir + "/" + currentRelPath) : "";
        customProc.command = ["sh", "-c", 'export VAULT="$1"; export REL_PATH="$2"; export FILE="$3"; ' + scriptCmd, "sh", settingsStore.resolvedVaultDir, currentRelPath, fullFile];
        customProc.running = true;
    }

    function loadNote(relPath) {
        if (!relPath)
            return ;

        if (currentRelPath !== "" && currentRelPath !== relPath)
            pushHistory(currentRelPath);

        if (isDirty && settingsStore.saveOnClose)
            saveCurrentNote();

        var pyRead = ["import os, sys, json", "args = iter(sys.argv)", "next(args)", "vault = next(args)", "rel = next(args)", "full = os.path.join(vault, rel)", "content = ''", "if os.path.isfile(full):", "    with open(full, 'r', encoding='utf-8', errors='replace') as f:", "        content = f.read()", "base = os.path.basename(rel)", "title = base[:-5] if base.lower().endswith('.norg') else (base[:-3] if base.lower().endswith('.md') else base)", "print(json.dumps({'relPath': rel, 'title': title, 'content': content}, ensure_ascii=False))"].join("\n");
        readProc.command = ["python3", "-c", pyRead, settingsStore.resolvedVaultDir, relPath];
        readProc.running = true;
    }

    function saveCurrentNote() {
        if (!currentRelPath)
            return ;

        autosaveTimer.stop();
        noteFileWriter.path = settingsStore.resolvedVaultDir + "/" + currentRelPath;
        noteFileWriter.setText(currentContent);
        isDirty = false;
    }

    function executeConfirmedCreate() {
        var target = confirmCreateTarget;
        var useDir = confirmCreateUseSelectedDir;
        confirmCreateVisible = false;
        confirmCreateTarget = "";
        confirmCreateUseSelectedDir = false;
        if (target !== "")
            openOrCreateWiki(target, useDir, true);

    }

    function openOrCreateWiki(name, useSelectedDir, allowCreate, initialBody) {
        var canCreate = (allowCreate === undefined) ? true : !!allowCreate;
        var extraBody = (initialBody === undefined || initialBody === null) ? "" : String(initialBody);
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

        if (isDirty && settingsStore.saveOnClose)
            saveCurrentNote();

        if (canCreate && treeEngine.selectedDir && treeEngine.collapsedDirs[treeEngine.selectedDir])
            treeEngine.toggleDirCollapse(treeEngine.selectedDir);

        var pyCreate = ["import os, sys, json", "args = iter(sys.argv)", "next(args)", "vault = next(args)", "target = next(args)", "norg_flag = next(args)", "all_vaults_raw = next(args)", "allow_flag = next(args)", "extra_body = next(args)", "norg = (norg_flag == '1')", "allow_create = (allow_flag == '1')", "os.makedirs(vault, exist_ok=True)", "vault_real = os.path.realpath(vault)", "excluded_roots = set()", "try:", "    for v in json.loads(all_vaults_raw):", "        vr = os.path.realpath(v)", "        if vr != vault_real:", "            excluded_roots.add(vr)", "except Exception:", "    pass", "exts = ('.norg', '.md') if norg else ('.md',)", "def resolve_path():", "    low = target.lower()", "    if low.endswith('.md') or low.endswith('.norg'):", "        p = os.path.join(vault, target)", "        if os.path.isfile(p): return target", "    for ext in exts:", "        cand = os.path.join(vault, target + ext)", "        if os.path.isfile(cand): return target + ext", "    if '/' not in target:", "        want = target.lower()", "        for r, dirs, files in os.walk(vault):", "            dirs[:] = [d for d in dirs if not d.startswith('.') and os.path.realpath(os.path.join(r, d)) not in excluded_roots]", "            for fn in files:", "                fn_low = fn.lower()", "                if fn_low in (want + '.norg', want + '.md') or fn_low == want:", "                    return os.path.relpath(os.path.join(r, fn), vault).replace(chr(92), '/')", "    if low.endswith('.md') or low.endswith('.norg'): return target", "    return target + '.md'", "rel = resolve_path()", "full = os.path.join(vault, rel)", "base = os.path.basename(rel)", "title = base[:-5] if base.lower().endswith('.norg') else (base[:-3] if base.lower().endswith('.md') else base)", "if not os.path.exists(full):", "    if not allow_create:", "        print(json.dumps({'missing': True, 'relPath': rel, 'title': title}, ensure_ascii=False))", "        sys.exit(0)", "    os.makedirs(os.path.dirname(full), exist_ok=True)", "    init_txt = ('* ' + title + chr(10) + '---' + chr(10)) if rel.lower().endswith('.norg') else ('# ' + title + chr(10) + '---' + chr(10))", "    if extra_body:", "        init_txt += extra_body + chr(10)", "    with open(full, 'w', encoding='utf-8') as f: f.write(init_txt)", "elif extra_body:", "    with open(full, 'a', encoding='utf-8') as f: f.write(chr(10) + extra_body + chr(10))", "with open(full, 'r', encoding='utf-8', errors='replace') as f: content = f.read()", "print(json.dumps({'relPath': rel, 'title': title, 'content': content}, ensure_ascii=False))"].join("\n");
        createProc.command = ["python3", "-c", pyCreate, settingsStore.resolvedVaultDir, target, settingsStore.enableNorg ? "1" : "0", JSON.stringify(settingsStore.allResolvedVaultDirs), canCreate ? "1" : "0", extraBody];
        createProc.running = true;
    }

    function createFolder(dirName) {
        var target = resolveTargetWithDir(dirName);
        if (!target)
            return ;

        if (treeEngine.selectedDir && treeEngine.collapsedDirs[treeEngine.selectedDir])
            treeEngine.toggleDirCollapse(treeEngine.selectedDir);

        mkdirProc.command = ["mkdir", "-p", settingsStore.resolvedVaultDir + "/" + target];
        mkdirProc.running = true;
    }

    function askDeleteNote() {
        if (!currentRelPath)
            return ;

        renameVisible = false;
        moveVisible = false;
        confirmCreateVisible = false;
        confirmDeleteType = "note";
        confirmDeleteTarget = currentRelPath;
        confirmDeleteVisible = true;
    }

    function askDeleteFolder() {
        if (!treeEngine.selectedDir)
            return ;

        renameVisible = false;
        moveVisible = false;
        confirmCreateVisible = false;
        confirmDeleteType = "folder";
        confirmDeleteTarget = treeEngine.selectedDir;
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

        settingsStore.removePinnedPath(target, kind === "folder");
        treeEngine.pendingRestoreTreeIndex = treeEngine.currentTreeIndex;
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
            if (treeEngine.selectedDir === target || treeEngine.selectedDir.startsWith(target + "/"))
                treeEngine.selectedDir = "";

        }
        deleteProc.command = ["dms", "trash", "put", settingsStore.resolvedVaultDir + "/" + target];
        deleteProc.running = true;
    }

    visible: false

    Process {
        id: readProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text);
                    if (data && data.relPath) {
                        noteIO.currentRelPath = data.relPath;
                        noteIO.currentTitle = data.title;
                        noteIO.currentContent = data.content;
                        noteIO.isDirty = false;
                        noteIO.settingsStore.updateSetting("lastNote", data.relPath);
                        noteIO.treeEngine.syncTreeToNote(data.relPath);
                        noteIO.treeEngine.refreshBacklinks();
                        noteIO.noteLoaded(data.relPath);
                    }
                } catch (e) {
                }
            }
        }

    }

    FileView {
        id: noteFileWriter

        blockLoading: true
        atomicWrites: true
        onSaveFailed: {
            if (noteIO.currentRelPath !== "") {
                fallbackMkdirProc.command = ["mkdir", "-p", (noteIO.settingsStore.resolvedVaultDir + "/" + noteIO.currentRelPath).replace(/\/[^\/]+$/, "")];
                fallbackMkdirProc.running = true;
            }
        }
    }

    Process {
        id: fallbackMkdirProc

        onExited: function(exitCode) {
            if (exitCode === 0 && noteIO.currentRelPath !== "") {
                noteFileWriter.path = noteIO.settingsStore.resolvedVaultDir + "/" + noteIO.currentRelPath;
                noteFileWriter.setText(noteIO.currentContent);
                noteIO.isDirty = false;
            }
        }
    }

    Process {
        id: createProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text);
                    if (data && data.missing === true) {
                        noteIO.renameVisible = false;
                        noteIO.moveVisible = false;
                        noteIO.confirmDeleteVisible = false;
                        noteIO.confirmCreateTarget = data.relPath || data.title;
                        noteIO.confirmCreateUseSelectedDir = false;
                        noteIO.confirmCreateVisible = true;
                        return ;
                    }
                    if (data && data.relPath) {
                        noteIO.currentRelPath = data.relPath;
                        noteIO.currentTitle = data.title;
                        noteIO.currentContent = data.content;
                        noteIO.isDirty = false;
                        noteIO.settingsStore.updateSetting("lastNote", data.relPath);
                        noteIO.treeEngine.syncTreeToNote(data.relPath);
                        noteIO.treeEngine.refreshTree();
                        noteIO.treeEngine.refreshBacklinks();
                        noteIO.noteCreated(data.relPath);
                    }
                } catch (e) {
                }
            }
        }

    }

    Process {
        id: mkdirProc

        onExited: noteIO.treeEngine.refreshTree()
    }

    Process {
        id: deleteProc

        onExited: noteIO.treeEngine.refreshTree()
    }

    Process {
        id: renameProc

        onExited: function(exitCode) {
            if (exitCode === 0) {
                const cleanNew = noteIO.renamePendingPath;
                noteIO.settingsStore.renamePinnedPath(noteIO.renameOldPath, cleanNew, noteIO.renameType === "folder");
                if (noteIO.renameType === "note") {
                    noteIO.currentRelPath = cleanNew;
                    noteIO.currentTitle = noteIO.stripNoteExt(cleanNew.split("/").pop());
                    noteIO.settingsStore.updateSetting("lastNote", cleanNew);
                } else if (noteIO.renameType === "folder") {
                    if (noteIO.currentRelPath.startsWith(noteIO.renameOldPath + "/")) {
                        noteIO.currentRelPath = cleanNew + noteIO.currentRelPath.slice(noteIO.renameOldPath.length);
                        noteIO.settingsStore.updateSetting("lastNote", noteIO.currentRelPath);
                    }
                    noteIO.treeEngine.selectedDir = cleanNew;
                }
            }
            noteIO.renameVisible = false;
            noteIO.treeEngine.refreshTree();
        }
    }

    Process {
        id: customProc

        onExited: {
            noteIO.treeEngine.refreshTree();
            noteIO.reloadCurrentNoteIfClean();
        }
    }

    Timer {
        id: autosaveTimer

        interval: 600
        repeat: false
        onTriggered: noteIO.saveCurrentNote()
    }

}

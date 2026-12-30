import QtQuick

Item {
    id: backend

    readonly property var snippets: settingsStore.snippets
    readonly property string snippetsFilePath: settingsStore.snippetsFilePath
    required property var pluginRoot
    property alias localOverrides: settingsStore.localOverrides
    readonly property string defaultCustomScripts: settingsStore.defaultCustomScripts
    readonly property var vaults: settingsStore.vaults
    readonly property int activeVaultIndex: settingsStore.activeVaultIndex
    readonly property string vaultDisplayMode: settingsStore.vaultDisplayMode
    readonly property var allResolvedVaultDirs: settingsStore.allResolvedVaultDirs
    readonly property var pinnedNotes: settingsStore.pinnedNotes
    readonly property string vaultPath: settingsStore.vaultPath
    readonly property string panelSide: settingsStore.panelSide
    readonly property bool windowMode: settingsStore.windowMode
    readonly property bool shiftFocusedWindow: settingsStore.shiftFocusedWindow
    readonly property bool saveOnClose: settingsStore.saveOnClose
    readonly property bool closeOnFocusLost: settingsStore.closeOnFocusLost
    readonly property bool enableNorg: settingsStore.enableNorg
    readonly property bool wrapTreeNames: settingsStore.wrapTreeNames
    readonly property bool startInPreview: settingsStore.startInPreview
    readonly property bool savedLastPreviewMode: settingsStore.savedLastPreviewMode
    readonly property bool showTooltips: settingsStore.showTooltips
    readonly property int panelWidth: settingsStore.panelWidth
    readonly property int windowWidth: settingsStore.windowWidth
    readonly property int windowHeight: settingsStore.windowHeight
    readonly property int sidebarWidth: settingsStore.sidebarWidth
    readonly property int editorFontSize: settingsStore.editorFontSize
    readonly property int previewZoom: settingsStore.previewZoom
    readonly property string noteNameTemplate: settingsStore.noteNameTemplate
    readonly property string savedLastNote: settingsStore.savedLastNote
    readonly property string rawCustomScripts: settingsStore.rawCustomScripts
    readonly property string resolvedVaultDir: settingsStore.resolvedVaultDir
    readonly property var parsedCustomScripts: settingsStore.parsedCustomScripts
    readonly property var availableDirs: treeEngine.availableDirs
    property alias treeModel: treeEngine.treeModel
    property alias vaultTreesCache: treeEngine.vaultTreesCache
    property alias vaultCollapsedDirs: treeEngine.vaultCollapsedDirs
    property alias tagsModel: treeEngine.tagsModel
    property alias backlinksModel: treeEngine.backlinksModel
    property alias collapsedDirs: treeEngine.collapsedDirs
    property alias searchQuery: treeEngine.searchQuery
    property alias initialTreeApplied: treeEngine.initialTreeApplied
    property alias programmaticTreeSync: treeEngine.programmaticTreeSync
    property alias selectedDir: treeEngine.selectedDir
    property alias currentTreeIndex: treeEngine.currentTreeIndex
    property alias pinnedAnchorTarget: treeEngine.pinnedAnchorTarget
    readonly property var visibleTreeModel: treeEngine.visibleTreeModel
    readonly property bool hasAnyExpandedDir: treeEngine.hasAnyExpandedDir
    property alias currentRelPath: noteIO.currentRelPath
    property alias currentTitle: noteIO.currentTitle
    property alias currentContent: noteIO.currentContent
    property alias isDirty: noteIO.isDirty
    property alias navHistory: noteIO.navHistory
    property alias isNavigatingBack: noteIO.isNavigatingBack
    property alias confirmDeleteVisible: noteIO.confirmDeleteVisible
    property alias confirmDeleteType: noteIO.confirmDeleteType
    property alias confirmDeleteTarget: noteIO.confirmDeleteTarget
    property alias confirmCreateVisible: noteIO.confirmCreateVisible
    property alias confirmCreateTarget: noteIO.confirmCreateTarget
    property alias renameVisible: noteIO.renameVisible
    property alias renameType: noteIO.renameType
    property alias renameOldPath: noteIO.renameOldPath
    property alias renamePendingPath: noteIO.renamePendingPath
    property alias moveVisible: noteIO.moveVisible
    property alias moveType: noteIO.moveType
    property alias moveOldPath: noteIO.moveOldPath
    readonly property int lineCount: noteIO.lineCount
    readonly property int charCount: noteIO.charCount

    signal noteLoaded(string relPath)
    signal noteCreated(string relPath)
    signal treeSynced(int index)
    signal renameRequested(string initialText, int selectStart)

    function reloadCurrentNoteIfClean() {
        noteIO.reloadCurrentNoteIfClean();
    }

    function getSetting(key, fallback) {
        return settingsStore.getSetting(key, fallback);
    }

    function updateSetting(key, val) {
        settingsStore.updateSetting(key, val);
    }

    function vaultDisplayName(idx) {
        return settingsStore.vaultDisplayName(idx);
    }

    function updateVaultField(idx, field, val) {
        settingsStore.updateVaultField(idx, field, val);
    }

    function addVault(pathVal, templateVal) {
        settingsStore.addVault(pathVal, templateVal);
    }

    function removeVault(idx) {
        settingsStore.removeVault(idx);
    }

    function isNotePinned(relPath, vaultIdx) {
        return settingsStore.isNotePinned(relPath, vaultIdx);
    }

    function togglePinNote(relPath, vaultIdx) {
        settingsStore.togglePinNote(relPath, vaultIdx);
    }

    function switchVault(idx, targetNoteRelPath) {
        if (idx < 0 || idx >= settingsStore.vaults.length)
            return ;

        if (idx === settingsStore.activeVaultIndex) {
            settingsStore.ensureVaultExpanded(idx);
            if (targetNoteRelPath)
                noteIO.loadNote(targetNoteRelPath);

            return ;
        }
        if (noteIO.isDirty && settingsStore.saveOnClose)
            noteIO.saveCurrentNote();

        var prevIdx = settingsStore.activeVaultIndex;
        var prevCache = Object.assign({
        }, treeEngine.vaultTreesCache);
        prevCache[String(prevIdx)] = treeEngine.treeModel;
        treeEngine.vaultTreesCache = prevCache;
        treeEngine.treeModel = prevCache[String(idx)] || new Array();
        var prevTags = Object.assign({
        }, treeEngine.vaultTagsCache);
        prevTags[String(prevIdx)] = treeEngine.tagsModel;
        treeEngine.vaultTagsCache = prevTags;
        treeEngine.tagsModel = prevTags[String(idx)] || new Array();
        if (!settingsStore.setActiveVaultIndex(idx))
            return ;

        settingsStore.ensureVaultExpanded(idx);
        noteIO.navHistory = new Array();
        noteIO.currentRelPath = "";
        noteIO.currentTitle = "";
        noteIO.currentContent = "";
        noteIO.isDirty = false;
        treeEngine.searchQuery = "";
        treeEngine.selectedDir = "";
        treeEngine.pendingNoteAfterSwitch = targetNoteRelPath || "";
        treeEngine.initialTreeApplied = false;
        treeEngine.refreshTreeForVault(idx);
    }

    function switchVaultWhileSearching(idx, targetNoteRelPath) {
        if (idx < 0 || idx >= settingsStore.vaults.length || !targetNoteRelPath)
            return ;

        if (noteIO.isDirty && settingsStore.saveOnClose)
            noteIO.saveCurrentNote();

        if (idx !== settingsStore.activeVaultIndex) {
            const prevIdx = settingsStore.activeVaultIndex;
            const prevCache = Object.assign({
            }, treeEngine.vaultTreesCache);
            prevCache[String(prevIdx)] = treeEngine.treeModel;
            treeEngine.vaultTreesCache = prevCache;
            treeEngine.treeModel = prevCache[String(idx)] || new Array();
            const prevTags = Object.assign({
            }, treeEngine.vaultTagsCache);
            prevTags[String(prevIdx)] = treeEngine.tagsModel;
            treeEngine.vaultTagsCache = prevTags;
            treeEngine.tagsModel = prevTags[String(idx)] || new Array();
            settingsStore.setActiveVaultIndex(idx);
            settingsStore.ensureVaultExpanded(idx);
        }
        noteIO.isNavigatingBack = true;
        noteIO.loadNote(targetNoteRelPath);
    }

    function switchVaultQuietly(idx, targetNoteRelPath) {
        if (idx < 0 || idx >= settingsStore.vaults.length || !targetNoteRelPath)
            return ;

        if (noteIO.isDirty && settingsStore.saveOnClose)
            noteIO.saveCurrentNote();

        if (idx !== settingsStore.activeVaultIndex) {
            const prevIdx = settingsStore.activeVaultIndex;
            const prevCache = Object.assign({
            }, treeEngine.vaultTreesCache);
            prevCache[String(prevIdx)] = treeEngine.treeModel;
            treeEngine.vaultTreesCache = prevCache;
            treeEngine.treeModel = prevCache[String(idx)] || new Array();
            const prevTags = Object.assign({
            }, treeEngine.vaultTagsCache);
            prevTags[String(prevIdx)] = treeEngine.tagsModel;
            treeEngine.vaultTagsCache = prevTags;
            treeEngine.tagsModel = prevTags[String(idx)] || new Array();
            settingsStore.setActiveVaultIndex(idx);
            settingsStore.ensureVaultExpanded(idx);
            treeEngine.selectedDir = "";
            if (!treeEngine.vaultTagsCache[String(idx)])
                treeEngine.refreshTreeForVault(idx);

        }
        noteIO.loadNote(targetNoteRelPath);
    }

    function toggleVaultAnchor(idx) {
        var wasExpanded = settingsStore.isVaultExpanded(idx);
        settingsStore.toggleVaultExpanded(idx);
        if (!wasExpanded) {
            if (idx !== settingsStore.activeVaultIndex && !treeEngine.vaultTreesCache[String(idx)])
                treeEngine.refreshTreeForVault(idx);

        }
    }

    function cycleVault() {
        var count = settingsStore.vaults.length;
        if (count <= 1)
            return ;

        var nextIdx = (settingsStore.activeVaultIndex + 1) % count;
        switchVault(nextIdx, "");
    }

    function applyFolderStateForNote(relPath) {
        treeEngine.applyFolderStateForNote(relPath);
    }

    function syncTreeToNote(relPath) {
        treeEngine.syncTreeToNote(relPath);
    }

    function toggleDirCollapse(dirRelPath, vaultIdx) {
        treeEngine.toggleDirCollapse(dirRelPath, vaultIdx);
    }

    function toggleCollapseAllDirs() {
        treeEngine.toggleCollapseAllDirs();
    }

    function refreshTree() {
        treeEngine.refreshTree();
    }

    function refreshBacklinks() {
        treeEngine.refreshBacklinks();
    }

    function flushOnClose() {
        noteIO.flushOnClose();
    }

    function markDirty(newText) {
        noteIO.markDirty(newText);
    }

    function stripNoteExt(pathStr) {
        return noteIO.stripNoteExt(pathStr);
    }

    function pushHistory(fromPath) {
        noteIO.pushHistory(fromPath);
    }

    function goBack() {
        noteIO.goBack();
    }

    function resolveTargetWithDir(name) {
        return noteIO.resolveTargetWithDir(name);
    }

    function createQuickNote() {
        noteIO.createQuickNote();
    }

    function prepareRename(treeItem) {
        noteIO.prepareRename(treeItem);
    }

    function prepareMove(treeItem) {
        noteIO.prepareMove(treeItem);
    }

    function executeMoveToDir(targetDir) {
        noteIO.executeMoveToDir(targetDir);
    }

    function executeRename(rawInput) {
        noteIO.executeRename(rawInput);
    }

    function runCustomScript(scriptCmd) {
        noteIO.runCustomScript(scriptCmd);
    }

    function loadNote(relPath) {
        noteIO.loadNote(relPath);
    }

    function saveCurrentNote() {
        noteIO.saveCurrentNote();
    }

    function openOrCreateWiki(name, useSelectedDir, allowCreate, initialBody) {
        noteIO.openOrCreateWiki(name, useSelectedDir, allowCreate, initialBody);
    }

    function executeConfirmedCreate() {
        noteIO.executeConfirmedCreate();
    }

    function createFolder(dirName) {
        noteIO.createFolder(dirName);
    }

    function askDeleteNote() {
        noteIO.askDeleteNote();
    }

    function askDeleteFolder() {
        noteIO.askDeleteFolder();
    }

    function executeConfirmedDelete() {
        noteIO.executeConfirmedDelete();
    }

    function openSnippetsFile() {
        settingsStore.openSnippetsFile();
    }

    visible: false

    VaultSettingsStore {
        id: settingsStore

        pluginRoot: backend.pluginRoot
    }

    VaultTreeEngine {
        id: treeEngine

        settingsStore: settingsStore
        noteIO: noteIO
        onTreeSynced: function(index) {
            backend.treeSynced(index);
        }
    }

    VaultNoteIO {
        id: noteIO

        settingsStore: settingsStore
        treeEngine: treeEngine
        onNoteLoaded: function(relPath) {
            backend.noteLoaded(relPath);
        }
        onNoteCreated: function(relPath) {
            backend.noteCreated(relPath);
        }
        onRenameRequested: function(initialText, selectStart) {
            backend.renameRequested(initialText, selectStart);
        }
    }

}

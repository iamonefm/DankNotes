import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets

ColumnLayout {
    id: sidebar

    required property var backend
    property bool treeFlashActive: false
    property bool vaultMenuOpen: false
    property int preSearchVaultIndex: -1
    property string preSearchRelPath: ""
    property bool isSearchPreviewing: false
    readonly property var focusedTreeItem: (treeView.activeFocus && treeView.currentIndex >= 0 && treeView.currentIndex < backend.visibleTreeModel.length) ? backend.visibleTreeModel[treeView.currentIndex] : null

    signal openNoteInEditor(string relPath, bool hideSidebar)
    signal insertLinkRequested(string relPath)

    function capturePreSearchState() {
        if (preSearchVaultIndex === -1) {
            preSearchVaultIndex = sidebar.backend.activeVaultIndex;
            preSearchRelPath = sidebar.backend.currentRelPath;
        }
    }

    function resetPreSearchState() {
        preSearchVaultIndex = -1;
        preSearchRelPath = "";
        isSearchPreviewing = false;
    }

    function focusSearch() {
        capturePreSearchState();
        searchInput.forceActiveFocus();
        searchInput.selectAll();
    }

    function focusNewNote() {
        newNoteInput.text = "";
        newNoteInput.forceActiveFocus();
    }

    function focusPinnedArea() {
        if (treeView.count <= 0)
            return ;

        treeView.currentIndex = 0;
        treeView.positionViewAtBeginning();
        treeView.forceActiveFocus();
        sidebar.treeFlashActive = true;
        treeFlashTimer.restart();
    }

    function focusTree() {
        if (treeView.count > 0 && treeView.currentIndex < 0)
            treeView.currentIndex = 0;

        treeView.forceActiveFocus();
        sidebar.treeFlashActive = true;
        treeFlashTimer.restart();
    }

    function selectTreeIndex(idx) {
        treeView.currentIndex = idx;
        treeView.positionViewAtIndex(idx, ListView.Contain);
    }

    function previewItem(item) {
        if (!item || (item.nodeType !== "item" && item.nodeType !== "pinned") || item.isDir)
            return ;

        var inSearch = (searchInput.text !== "" || sidebar.backend.searchQuery !== "");
        if (inSearch) {
            capturePreSearchState();
            isSearchPreviewing = true;
            sidebar.backend.isNavigatingBack = true;
            if (item.vaultIndex !== sidebar.backend.activeVaultIndex)
                sidebar.backend.switchVaultWhileSearching(item.vaultIndex, item.relPath);
            else if (item.relPath !== sidebar.backend.currentRelPath)
                sidebar.backend.loadNote(item.relPath);
            return ;
        }
        if (item.nodeType === "pinned")
            sidebar.backend.pinnedAnchorTarget = {
            "vaultIndex": item.vaultIndex,
            "relPath": item.relPath
        };
        else
            sidebar.backend.pinnedAnchorTarget = null;
        if (item.vaultIndex !== sidebar.backend.activeVaultIndex)
            sidebar.backend.switchVaultQuietly(item.vaultIndex, item.relPath);
        else if (item.relPath !== sidebar.backend.currentRelPath)
            sidebar.backend.loadNote(item.relPath);
    }

    function selectNextItem() {
        if (treeView.count <= 0)
            return ;

        var nextIdx = Math.min(treeView.count - 1, Math.max(0, treeView.currentIndex + 1));
        selectTreeIndex(nextIdx);
        previewItem(sidebar.backend.visibleTreeModel[nextIdx]);
    }

    function selectPrevItem() {
        if (treeView.count <= 0)
            return ;

        var prevIdx = Math.max(0, treeView.currentIndex - 1);
        selectTreeIndex(prevIdx);
        previewItem(sidebar.backend.visibleTreeModel[prevIdx]);
    }

    function clearSearchIfActive() {
        if (searchInput.text !== "" || sidebar.backend.searchQuery !== "") {
            searchDebounceTimer.stop();
            searchInput.text = "";
            sidebar.backend.searchQuery = "";
            sidebar.backend.refreshTree();
        }
        resetPreSearchState();
    }

    function cancelSearchAndRestore() {
        var restoreV = preSearchVaultIndex;
        var restorePath = preSearchRelPath;
        var wasPreviewing = isSearchPreviewing;
        searchDebounceTimer.stop();
        searchInput.text = "";
        sidebar.backend.searchQuery = "";
        resetPreSearchState();
        if (wasPreviewing && restoreV >= 0) {
            sidebar.backend.isNavigatingBack = true;
            if (restoreV !== sidebar.backend.activeVaultIndex) {
                sidebar.backend.switchVault(restoreV, restorePath);
            } else if (restorePath !== "" && restorePath !== sidebar.backend.currentRelPath) {
                sidebar.backend.loadNote(restorePath);
                sidebar.backend.refreshTree();
            } else {
                sidebar.backend.refreshTree();
            }
        } else {
            sidebar.backend.refreshTree();
        }
        focusTree();
    }

    spacing: Theme.spacingXS

    Timer {
        id: treeFlashTimer

        interval: 450
        repeat: false
        onTriggered: sidebar.treeFlashActive = false
    }

    Timer {
        id: navPreviewTimer

        interval: 120
        repeat: false
        onTriggered: {
            if (treeView.currentIndex >= 0 && treeView.currentIndex < sidebar.backend.visibleTreeModel.length)
                sidebar.previewItem(sidebar.backend.visibleTreeModel[treeView.currentIndex]);

        }
    }

    Timer {
        id: searchDebounceTimer

        interval: 150
        repeat: false
        onTriggered: sidebar.backend.refreshTree()
    }

    ColumnLayout {
        visible: sidebar.backend.vaults.length > 1 && sidebar.backend.vaultDisplayMode === "pill"
        Layout.fillWidth: true
        spacing: Theme.spacingXS * 0.5

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            radius: Theme.cornerRadius * 0.75
            color: vaultPillMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
            border.color: sidebar.vaultMenuOpen ? Theme.primary : Theme.outlineVariant
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spacingXS + 2
                anchors.rightMargin: Theme.spacingXS
                spacing: Theme.spacingXS

                DIcon {
                    name: "database"
                    size: Theme.iconSizeSmall - 3
                    color: Theme.primary
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: sidebar.backend.vaultDisplayName(sidebar.backend.activeVaultIndex)
                    font.pixelSize: Theme.fontSizeSmall - 1
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                    elide: Text.ElideRight
                }

                DIcon {
                    name: sidebar.vaultMenuOpen ? "expand_less" : "expand_more"
                    size: Theme.iconSizeSmall - 2
                    color: Theme.surfaceVariantText
                }

                Rectangle {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                    radius: Theme.cornerRadius * 0.5
                    color: nextVaultMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                    DIcon {
                        anchors.centerIn: parent
                        name: "swap_horiz"
                        size: Theme.iconSizeSmall - 3
                        color: Theme.surfaceVariantText
                    }

                    MouseArea {
                        id: nextVaultMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            sidebar.vaultMenuOpen = false;
                            sidebar.backend.cycleVault();
                        }
                    }

                }

            }

            MouseArea {
                id: vaultPillMouse

                anchors.fill: parent
                anchors.rightMargin: 22
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: sidebar.vaultMenuOpen = !sidebar.vaultMenuOpen
            }

        }

        Rectangle {
            visible: sidebar.vaultMenuOpen
            Layout.fillWidth: true
            implicitHeight: vaultMenuCol.implicitHeight + Theme.spacingXS + 2
            radius: Theme.cornerRadius * 0.75
            color: Theme.surfaceContainerHighest
            border.color: Theme.outlineVariant
            border.width: 1

            ColumnLayout {
                id: vaultMenuCol

                anchors.fill: parent
                anchors.margins: Theme.spacingXS * 0.75
                spacing: Theme.spacingXS * 0.5

                Repeater {
                    model: sidebar.backend.vaults

                    Rectangle {
                        id: vaultDelegate

                        required property var modelData
                        required property int index
                        readonly property bool isCurrent: (typeof sidebar !== "undefined" && sidebar && sidebar.backend) ? (vaultDelegate.index === sidebar.backend.activeVaultIndex) : false

                        Layout.fillWidth: true
                        height: 24
                        radius: Theme.cornerRadius * 0.5
                        color: vaultDelegate.isCurrent ? Theme.primary : (vItemMouse.containsMouse ? Theme.surfaceContainerHigh : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.spacingXS + 2
                            anchors.rightMargin: Theme.spacingXS + 2
                            spacing: Theme.spacingXS

                            DIcon {
                                name: vaultDelegate.isCurrent ? "check" : "database"
                                size: Theme.iconSizeSmall - 4
                                color: vaultDelegate.isCurrent ? Theme.onPrimary : Theme.secondary
                            }

                            StyledText {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: (typeof sidebar !== "undefined" && sidebar && sidebar.backend) ? sidebar.backend.vaultDisplayName(vaultDelegate.index) : ""
                                font.pixelSize: Theme.fontSizeSmall - 1
                                font.weight: vaultDelegate.isCurrent ? Font.Medium : Font.Normal
                                color: vaultDelegate.isCurrent ? Theme.onPrimary : Theme.surfaceText
                                elide: Text.ElideRight
                            }

                        }

                        MouseArea {
                            id: vItemMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (typeof sidebar === "undefined" || !sidebar || !sidebar.backend)
                                    return ;

                                sidebar.vaultMenuOpen = false;
                                sidebar.backend.switchVault(vaultDelegate.index, "");
                            }
                        }

                    }

                }

            }

        }

    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 28
        radius: Theme.cornerRadius * 0.75
        color: Theme.surfaceContainerHigh

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.spacingXS + 2
            anchors.rightMargin: Theme.spacingXS
            spacing: Theme.spacingXS * 0.5

            DIcon {
                name: "search"
                size: Theme.iconSizeSmall - 3
                color: Theme.surfaceVariantText
            }

            TextInput {
                id: searchInput

                Layout.fillWidth: true
                Layout.minimumWidth: 0
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeSmall - 1
                clip: true
                text: sidebar.backend.searchQuery
                onActiveFocusChanged: {
                    if (activeFocus)
                        sidebar.capturePreSearchState();

                }
                onTextChanged: {
                    if (sidebar.backend.searchQuery !== text) {
                        if (text !== "")
                            sidebar.capturePreSearchState();

                        sidebar.backend.searchQuery = text;
                        searchDebounceTimer.restart();
                    }
                }
                Keys.onEscapePressed: function(event) {
                    sidebar.cancelSearchAndRestore();
                    event.accepted = true;
                }
                Keys.onDownPressed: {
                    treeView.forceActiveFocus();
                    if (treeView.count > 0) {
                        if (treeView.currentIndex < 0)
                            treeView.currentIndex = 0;

                        sidebar.previewItem(sidebar.backend.visibleTreeModel[treeView.currentIndex]);
                    }
                }
                Keys.onReturnPressed: {
                    if (treeView.count > 0) {
                        treeView.currentIndex = 0;
                        let first = sidebar.backend.visibleTreeModel[0];
                        if (first && (first.nodeType === "item" || first.nodeType === "pinned") && !first.isDir) {
                            sidebar.resetPreSearchState();
                            if (first.vaultIndex !== sidebar.backend.activeVaultIndex) {
                                searchDebounceTimer.stop();
                                searchInput.text = "";
                                sidebar.backend.switchVault(first.vaultIndex, first.relPath);
                            } else {
                                sidebar.clearSearchIfActive();
                                sidebar.openNoteInEditor(first.relPath, false);
                            }
                        } else {
                            treeView.forceActiveFocus();
                        }
                    }
                }

                Text {
                    anchors.fill: parent
                    text: I18n.trFor("dankNotes", "Search (Ctrl+B)...")
                    color: Theme.surfaceVariantText
                    font: parent.font
                    elide: Text.ElideRight
                    visible: !searchInput.text
                }

            }

            Rectangle {
                visible: searchInput.text !== ""
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                radius: Theme.cornerRadius * 0.5
                color: clearSearchMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: "close"
                    size: Theme.iconSizeSmall - 4
                    color: Theme.surfaceVariantText
                }

                MouseArea {
                    id: clearSearchMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sidebar.cancelSearchAndRestore()
                }

            }

            Rectangle {
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                radius: Theme.cornerRadius * 0.5
                color: collapseAllMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: sidebar.backend.hasAnyExpandedDir ? "unfold_less" : "unfold_more"
                    size: Theme.iconSizeSmall - 2
                    color: Theme.surfaceVariantText
                }

                MouseArea {
                    id: collapseAllMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sidebar.backend.toggleCollapseAllDirs()
                }

            }

        }

    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 28
        radius: Theme.cornerRadius * 0.75
        color: Theme.surfaceContainerHigh

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.spacingXS + 2
            anchors.rightMargin: Theme.spacingXS
            spacing: Theme.spacingXS * 0.5

            TextInput {
                id: newNoteInput

                Layout.fillWidth: true
                Layout.minimumWidth: 0
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeSmall - 1
                clip: true
                onAccepted: {
                    var val = text.trim();
                    if (val !== "") {
                        const cur = (treeView.currentIndex >= 0 && treeView.currentIndex < sidebar.backend.visibleTreeModel.length) ? sidebar.backend.visibleTreeModel[treeView.currentIndex] : null;
                        if (cur && cur.vaultIndex !== undefined && cur.vaultIndex !== sidebar.backend.activeVaultIndex)
                            sidebar.backend.switchVault(cur.vaultIndex, "");

                        if (val.endsWith("/"))
                            sidebar.backend.createFolder(val.slice(0, -1));
                        else
                            sidebar.backend.openOrCreateWiki(val, true);
                        text = "";
                    }
                }

                Text {
                    anchors.fill: parent
                    text: sidebar.backend.selectedDir ? I18n.trFor("dankNotes", "In /%1...").arg(sidebar.backend.selectedDir.split("/").pop()) : I18n.trFor("dankNotes", "File or folder (Ctrl+N)")
                    color: Theme.surfaceVariantText
                    font: parent.font
                    elide: Text.ElideRight
                    visible: !newNoteInput.text
                }

            }

            Rectangle {
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                radius: Theme.cornerRadius * 0.5
                color: mkdirBtnMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: "create_new_folder"
                    size: Theme.iconSizeSmall - 3
                    color: Theme.primary
                }

                MouseArea {
                    id: mkdirBtnMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (newNoteInput.text.trim() !== "") {
                            sidebar.backend.createFolder(newNoteInput.text.trim());
                            newNoteInput.text = "";
                        }
                    }
                }

            }

            Rectangle {
                visible: sidebar.backend.selectedDir !== ""
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                radius: Theme.cornerRadius * 0.5
                color: rmdirBtnMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: "folder_delete"
                    size: Theme.iconSizeSmall - 3
                    color: Theme.error
                }

                MouseArea {
                    id: rmdirBtnMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var cur = (treeView.currentIndex >= 0 && treeView.currentIndex < sidebar.backend.visibleTreeModel.length) ? sidebar.backend.visibleTreeModel[treeView.currentIndex] : null;
                        if (cur && cur.isDir && cur.vaultIndex !== undefined && cur.vaultIndex !== sidebar.backend.activeVaultIndex) {
                            sidebar.backend.switchVault(cur.vaultIndex, "");
                            sidebar.backend.selectedDir = cur.relPath;
                        }
                        sidebar.backend.askDeleteFolder();
                    }
                }

            }

        }

    }

    DListView {
        id: treeView

        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: Theme.spacingXS * 0.5
        focus: true
        keyNavigationEnabled: true
        model: sidebar.backend.visibleTreeModel
        highlightFollowsCurrentItem: true
        onCurrentIndexChanged: {
            sidebar.backend.currentTreeIndex = treeView.currentIndex;
            if (!sidebar.backend.programmaticTreeSync && treeView.activeFocus && treeView.currentIndex >= 0 && treeView.currentIndex < sidebar.backend.visibleTreeModel.length) {
                const item = sidebar.backend.visibleTreeModel[treeView.currentIndex];
                if (item) {
                    if (item.nodeType === "item" && item.isDir) {
                        sidebar.backend.selectedDir = item.relPath;
                    } else if (item.nodeType === "item" || item.nodeType === "pinned") {
                        sidebar.backend.selectedDir = "";
                        navPreviewTimer.restart();
                    }
                }
            }
        }
        Keys.onUpPressed: function(event) {
            if (event.modifiers & Qt.AltModifier) {
                sidebar.focusPinnedArea();
                event.accepted = true;
            } else {
                treeView.decrementCurrentIndex();
            }
        }
        Keys.onDownPressed: treeView.incrementCurrentIndex()
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape && (searchInput.text !== "" || sidebar.backend.searchQuery !== "")) {
                sidebar.cancelSearchAndRestore();
                event.accepted = true;
                return ;
            }
            if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_V) {
                sidebar.backend.cycleVault();
                event.accepted = true;
                return ;
            }
            if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Up) {
                sidebar.focusPinnedArea();
                event.accepted = true;
                return ;
            }
            var item = (treeView.currentIndex >= 0 && treeView.currentIndex < sidebar.backend.visibleTreeModel.length) ? sidebar.backend.visibleTreeModel[treeView.currentIndex] : null;
            if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_P) {
                if (item && !item.isDir && item.relPath)
                    sidebar.backend.togglePinNote(item.relPath, item.vaultIndex);
                else if (sidebar.backend.currentRelPath !== "")
                    sidebar.backend.togglePinNote(sidebar.backend.currentRelPath, sidebar.backend.activeVaultIndex);
                event.accepted = true;
                return ;
            }
            if (event.key === Qt.Key_J) {
                treeView.incrementCurrentIndex();
                event.accepted = true;
            } else if (event.key === Qt.Key_K) {
                treeView.decrementCurrentIndex();
                event.accepted = true;
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                if (item && item.nodeType === "vault_anchor" && item.isVaultExpanded) {
                    sidebar.backend.toggleVaultAnchor(item.vaultIndex);
                } else if (item && item.nodeType === "item" && item.isDir && !sidebar.backend.collapsedDirs[item.relPath]) {
                    sidebar.backend.toggleDirCollapse(item.relPath, item.vaultIndex);
                } else if (sidebar.backend.selectedDir !== "") {
                    const idx = sidebar.backend.selectedDir.lastIndexOf("/");
                    sidebar.backend.selectedDir = idx > 0 ? sidebar.backend.selectedDir.slice(0, idx) : "";
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                if (item && item.nodeType === "vault_anchor") {
                    if (!item.isVaultExpanded)
                        sidebar.backend.toggleVaultAnchor(item.vaultIndex);

                    sidebar.backend.switchVault(item.vaultIndex, "");
                } else if (item && item.nodeType === "item" && item.isDir && sidebar.backend.collapsedDirs[item.relPath]) {
                    sidebar.backend.toggleDirCollapse(item.relPath, item.vaultIndex);
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (item) {
                    if (item.nodeType === "vault_anchor") {
                        if (!item.isVaultExpanded)
                            sidebar.backend.toggleVaultAnchor(item.vaultIndex);

                        sidebar.backend.switchVault(item.vaultIndex, "");
                    } else if (item.vaultIndex !== sidebar.backend.activeVaultIndex) {
                        sidebar.resetPreSearchState();
                        searchDebounceTimer.stop();
                        searchInput.text = "";
                        if (item.isDir) {
                            sidebar.backend.switchVault(item.vaultIndex, "");
                            sidebar.backend.selectedDir = item.relPath;
                        } else {
                            sidebar.backend.switchVault(item.vaultIndex, item.relPath);
                        }
                    } else if (item.isDir) {
                        sidebar.backend.selectedDir = (sidebar.backend.selectedDir === item.relPath) ? "" : item.relPath;
                        sidebar.backend.toggleDirCollapse(item.relPath, item.vaultIndex);
                    } else {
                        sidebar.clearSearchIfActive();
                        sidebar.openNoteInEditor(item.relPath, !!(event.modifiers & Qt.ShiftModifier));
                    }
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_Backspace) {
                if (sidebar.backend.selectedDir !== "") {
                    const bIdx = sidebar.backend.selectedDir.lastIndexOf("/");
                    sidebar.backend.selectedDir = bIdx > 0 ? sidebar.backend.selectedDir.slice(0, bIdx) : "";
                    event.accepted = true;
                }
            }
        }

        Rectangle {
        }

        highlight: Rectangle {
            radius: Theme.cornerRadius * 0.75
            color: treeView.activeFocus ? Theme.withAlpha(Theme.surfaceText, 0.05) : "transparent"
            border.width: 0
        }

        delegate: Component {
            Rectangle {
                id: delegateRoot

                required property var modelData
                required property int index
                readonly property bool isVaultAnchor: modelData.nodeType === "vault_anchor"
                readonly property bool isPinnedHeader: modelData.nodeType === "pinned"
                readonly property bool isActiveVaultRoot: isVaultAnchor && modelData.vaultIndex === sidebar.backend.activeVaultIndex
                readonly property bool isInActiveVault: modelData.vaultIndex === sidebar.backend.activeVaultIndex
                readonly property bool isNoteSelected: !isVaultAnchor && isInActiveVault && !modelData.isDir && modelData.relPath === sidebar.backend.currentRelPath
                readonly property bool isDirSelected: !isVaultAnchor && isInActiveVault && modelData.isDir && modelData.relPath === sidebar.backend.selectedDir
                readonly property bool isDirCollapsed: !isVaultAnchor && modelData.isDir && !!(sidebar.backend.vaultCollapsedDirs[String(modelData.vaultIndex)] || ({
                }))[modelData.relPath]
                readonly property bool isNorgFile: !isVaultAnchor && !modelData.isDir && modelData.relPath.toLowerCase().endsWith(".norg")
                readonly property bool isItemPinned: !isVaultAnchor && !modelData.isDir && (!!modelData.isPinned || isPinnedHeader)
                readonly property bool isKeyboardCursor: treeView.activeFocus && index === treeView.currentIndex
                readonly property bool isFlashing: sidebar.treeFlashActive && (isNoteSelected || isDirSelected || index === treeView.currentIndex)
                readonly property int baseRowHeight: sidebar.backend.wrapTreeNames ? Math.max(26, nodeLabel.implicitHeight + Theme.spacingS) : 26

                width: ListView.view.width
                height: baseRowHeight + (modelData.hasDividerAfter ? 6 : 0)
                radius: Theme.cornerRadius * 0.75
                color: isFlashing ? Theme.primary : ((isNoteSelected || isDirSelected) ? Theme.surfaceContainerHighest : ((isKeyboardCursor || nodeMouse.containsMouse) ? Theme.surfaceContainerHigh : "transparent"))

                Rectangle {
                    visible: delegateRoot.isKeyboardCursor && !delegateRoot.isFlashing
                    anchors.left: parent.left
                    anchors.leftMargin: 2
                    anchors.top: parent.top
                    anchors.topMargin: 5
                    height: delegateRoot.baseRowHeight - 10
                    width: 2.5
                    radius: 1.5
                    color: Theme.primary
                }

                RowLayout {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: delegateRoot.baseRowHeight
                    anchors.leftMargin: Theme.spacingXS + (delegateRoot.modelData.depth * 12)
                    anchors.rightMargin: Theme.spacingXS
                    spacing: Theme.spacingXS * 0.75

                    Item {
                        visible: !delegateRoot.isPinnedHeader
                        Layout.alignment: sidebar.backend.wrapTreeNames ? Qt.AlignTop : Qt.AlignVCenter
                        Layout.topMargin: sidebar.backend.wrapTreeNames ? 3 : 0
                        Layout.preferredWidth: 14
                        Layout.preferredHeight: 20

                        DIcon {
                            visible: delegateRoot.modelData.isDir
                            anchors.centerIn: parent
                            name: delegateRoot.isVaultAnchor ? (delegateRoot.modelData.isVaultExpanded ? "expand_more" : "chevron_right") : (delegateRoot.isDirCollapsed ? "chevron_right" : "expand_more")
                            size: Theme.iconSizeSmall - 3
                            color: delegateRoot.isFlashing ? Theme.onPrimary : Theme.surfaceVariantText
                        }

                        Rectangle {
                            visible: !delegateRoot.isVaultAnchor && !delegateRoot.modelData.isDir && (nodeMouse.containsMouse || pinBtnMouse.containsMouse)
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            radius: Theme.cornerRadius * 0.5
                            color: pinBtnMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                            DIcon {
                                anchors.centerIn: parent
                                name: delegateRoot.isItemPinned ? "close" : "star"
                                size: Theme.iconSizeSmall - 4
                                color: delegateRoot.isFlashing ? Theme.onPrimary : (delegateRoot.isItemPinned ? Theme.surfaceVariantText : (Theme.warning || Theme.primary))
                            }

                            MouseArea {
                                id: pinBtnMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: sidebar.backend.togglePinNote(delegateRoot.modelData.relPath, delegateRoot.modelData.vaultIndex)
                            }

                        }

                        MouseArea {
                            visible: delegateRoot.modelData.isDir
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (delegateRoot.isVaultAnchor)
                                    sidebar.backend.toggleVaultAnchor(delegateRoot.modelData.vaultIndex);
                                else
                                    sidebar.backend.toggleDirCollapse(delegateRoot.modelData.relPath, delegateRoot.modelData.vaultIndex);
                            }
                        }

                    }

                    Item {
                        Layout.alignment: sidebar.backend.wrapTreeNames ? Qt.AlignTop : Qt.AlignVCenter
                        Layout.topMargin: sidebar.backend.wrapTreeNames ? 4 : 0
                        Layout.leftMargin: delegateRoot.isPinnedHeader ? 3 : 0
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 18

                        DIcon {
                            anchors.centerIn: parent
                            name: delegateRoot.isPinnedHeader && (nodeMouse.containsMouse || headerUnpinMouse.containsMouse) ? "close" : (delegateRoot.isVaultAnchor ? "database" : (delegateRoot.modelData.isDir ? (delegateRoot.isDirCollapsed ? "folder" : "folder_open") : (delegateRoot.isItemPinned ? "star" : "article")))
                            size: Theme.iconSizeSmall - 3
                            color: delegateRoot.isFlashing ? Theme.onPrimary : (delegateRoot.isPinnedHeader && (nodeMouse.containsMouse || headerUnpinMouse.containsMouse) ? Theme.surfaceText : (delegateRoot.isVaultAnchor ? (delegateRoot.isActiveVaultRoot ? Theme.primary : Theme.secondary) : (delegateRoot.modelData.isDir ? Theme.primary : (delegateRoot.isItemPinned ? (Theme.warning || Theme.primary) : (delegateRoot.isNoteSelected ? Theme.primary : (delegateRoot.isNorgFile ? Theme.secondary : Theme.surfaceVariantText))))))
                        }

                        MouseArea {
                            id: headerUnpinMouse

                            visible: delegateRoot.isPinnedHeader
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sidebar.backend.togglePinNote(delegateRoot.modelData.relPath, delegateRoot.modelData.vaultIndex)
                        }

                    }

                    StyledText {
                        id: nodeLabel

                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        text: delegateRoot.modelData.name
                        font.pixelSize: Theme.fontSizeSmall - 1
                        font.weight: (delegateRoot.modelData.isDir || delegateRoot.isVaultAnchor || delegateRoot.isPinnedHeader) ? Font.Medium : Font.Normal
                        color: delegateRoot.isFlashing ? Theme.onPrimary : ((delegateRoot.isNoteSelected || delegateRoot.isDirSelected || delegateRoot.isActiveVaultRoot) ? Theme.surfaceText : Theme.surfaceVariantText)
                        wrapMode: sidebar.backend.wrapTreeNames ? Text.Wrap : Text.NoWrap
                        maximumLineCount: sidebar.backend.wrapTreeNames ? 4 : 1
                        elide: sidebar.backend.wrapTreeNames ? Text.ElideNone : Text.ElideRight
                    }

                    Rectangle {
                        visible: !!delegateRoot.modelData.vaultBadge && delegateRoot.modelData.vaultBadge !== ""
                        Layout.alignment: sidebar.backend.wrapTreeNames ? Qt.AlignTop : Qt.AlignVCenter
                        Layout.topMargin: sidebar.backend.wrapTreeNames ? 5 : 0
                        Layout.preferredHeight: 16
                        Layout.preferredWidth: Math.min(64, badgeTxt.implicitWidth + Theme.spacingS)
                        radius: Theme.cornerRadius * 0.5
                        color: delegateRoot.isFlashing ? Theme.withAlpha(Theme.onPrimary, 0.2) : Theme.surfaceContainerHighest

                        StyledText {
                            id: badgeTxt

                            anchors.centerIn: parent
                            width: parent.width - Theme.spacingXS - 2
                            horizontalAlignment: Text.AlignHCenter
                            text: delegateRoot.modelData.vaultBadge || ""
                            font.pixelSize: Theme.fontSizeSmall - 3
                            color: delegateRoot.isFlashing ? Theme.onPrimary : Theme.secondary
                            elide: Text.ElideRight
                        }

                    }

                }

                Rectangle {
                    visible: !!delegateRoot.modelData.hasDividerAfter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2
                    height: 1
                    color: Theme.outlineVariant
                    opacity: 0.45
                }

                MouseArea {
                    id: nodeMouse

                    anchors.fill: parent
                    anchors.leftMargin: delegateRoot.isPinnedHeader ? 22 : (18 + (delegateRoot.modelData.depth * 12))
                    anchors.rightMargin: 0
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: function(mouse) {
                        sidebar.backend.pinnedAnchorTarget = (delegateRoot.modelData.nodeType === "pinned") ? {
                            "vaultIndex": delegateRoot.modelData.vaultIndex,
                            "relPath": delegateRoot.modelData.relPath
                        } : null;
                        if (delegateRoot.isVaultAnchor) {
                            sidebar.backend.switchVault(delegateRoot.modelData.vaultIndex, "");
                            return ;
                        }
                        if (!delegateRoot.modelData.isDir && (mouse.modifiers & Qt.ControlModifier)) {
                            sidebar.insertLinkRequested(delegateRoot.modelData.relPath);
                            return ;
                        }
                        sidebar.backend.programmaticTreeSync = true;
                        treeView.currentIndex = delegateRoot.index;
                        sidebar.backend.programmaticTreeSync = false;
                        treeView.forceActiveFocus();
                        if (delegateRoot.modelData.vaultIndex !== sidebar.backend.activeVaultIndex) {
                            sidebar.resetPreSearchState();
                            searchDebounceTimer.stop();
                            searchInput.text = "";
                            if (delegateRoot.modelData.isDir) {
                                sidebar.backend.switchVault(delegateRoot.modelData.vaultIndex, "");
                                sidebar.backend.selectedDir = delegateRoot.modelData.relPath;
                            } else {
                                sidebar.backend.switchVault(delegateRoot.modelData.vaultIndex, delegateRoot.modelData.relPath);
                            }
                            return ;
                        }
                        if (delegateRoot.modelData.isDir) {
                            sidebar.backend.selectedDir = (sidebar.backend.selectedDir === delegateRoot.modelData.relPath) ? "" : delegateRoot.modelData.relPath;
                        } else {
                            sidebar.backend.selectedDir = "";
                            var inSearch = (searchInput.text !== "" || sidebar.backend.searchQuery !== "");
                            if (inSearch) {
                                sidebar.capturePreSearchState();
                                sidebar.isSearchPreviewing = true;
                                sidebar.backend.isNavigatingBack = true;
                            }
                            sidebar.backend.loadNote(delegateRoot.modelData.relPath);
                        }
                    }
                    onDoubleClicked: function(mouse) {
                        if (mouse.modifiers & Qt.ControlModifier)
                            return ;

                        var sb = (typeof sidebar !== "undefined") ? sidebar : null;
                        var itemData = delegateRoot.modelData;
                        if (!sb || !itemData)
                            return ;

                        if (delegateRoot.isVaultAnchor) {
                            sb.backend.toggleVaultAnchor(itemData.vaultIndex);
                            return ;
                        }
                        if (itemData.isDir) {
                            sb.backend.toggleDirCollapse(itemData.relPath, itemData.vaultIndex);
                        } else {
                            var targetPath = itemData.relPath;
                            sb.clearSearchIfActive();
                            sb.openNoteInEditor(targetPath, true);
                        }
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: 220
                    }

                }

            }

        }

    }

    Rectangle {
        visible: sidebar.backend.tagsModel.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.outlineVariant
        opacity: 0.4
    }

    DFlickable {
        id: tagFlickable

        readonly property var rootSidebar: sidebar

        visible: sidebar.backend.tagsModel.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(68, tagFlow.implicitHeight)
        clip: true
        contentWidth: tagFlickable.width
        contentHeight: tagFlow.implicitHeight

        Flow {
            id: tagFlow

            width: tagFlickable.width
            spacing: Theme.spacingXS

            Repeater {
                model: sidebar.backend.tagsModel

                Rectangle {
                    id: tagDelegate

                    required property var modelData
                    readonly property bool isActiveTag: (tagFlickable.rootSidebar && tagFlickable.rootSidebar.backend && modelData) ? (tagFlickable.rootSidebar.backend.searchQuery.toLowerCase() === modelData.tag.toLowerCase()) : false

                    height: 20
                    width: tagLabel.implicitWidth + Theme.spacingS + 2
                    radius: Theme.cornerRadius * 0.5
                    color: tagDelegate.isActiveTag ? Theme.primary : (tagMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)

                    StyledText {
                        id: tagLabel

                        anchors.centerIn: parent
                        text: tagDelegate.modelData.tag
                        font.pixelSize: Theme.fontSizeSmall - 3
                        color: tagDelegate.isActiveTag ? Theme.onPrimary : Theme.surfaceVariantText
                    }

                    MouseArea {
                        id: tagMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var sb = tagFlickable.rootSidebar;
                            if (!sb || !sb.backend)
                                return ;

                            var nextQ = tagDelegate.isActiveTag ? "" : tagDelegate.modelData.tag;
                            searchInput.text = nextQ;
                            sb.backend.searchQuery = nextQ;
                            sb.backend.refreshTree();
                        }
                    }

                }

            }

        }

    }

}

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets

ColumnLayout {
    id: sidebar

    required property var backend
    property bool treeFlashActive: false
    readonly property var focusedTreeItem: (treeView.activeFocus && treeView.currentIndex >= 0 && treeView.currentIndex < backend.visibleTreeModel.length) ? backend.visibleTreeModel[treeView.currentIndex] : null

    signal openNoteInEditor(string relPath, bool hideSidebar)
    signal insertLinkRequested(string relPath)

    function focusSearch() {
        searchInput.forceActiveFocus();
        searchInput.selectAll();
    }

    function focusNewNote() {
        newNoteInput.text = "";
        newNoteInput.forceActiveFocus();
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

    function selectNextItem() {
        if (treeView.count <= 0)
            return ;

        var nextIdx = Math.min(treeView.count - 1, Math.max(0, treeView.currentIndex + 1));
        selectTreeIndex(nextIdx);
        var item = sidebar.backend.visibleTreeModel[nextIdx];
        if (item && !item.isDir && item.relPath !== sidebar.backend.currentRelPath)
            sidebar.backend.loadNote(item.relPath);

    }

    function selectPrevItem() {
        if (treeView.count <= 0)
            return ;

        var prevIdx = Math.max(0, treeView.currentIndex - 1);
        selectTreeIndex(prevIdx);
        var item = sidebar.backend.visibleTreeModel[prevIdx];
        if (item && !item.isDir && item.relPath !== sidebar.backend.currentRelPath)
            sidebar.backend.loadNote(item.relPath);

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
            if (treeView.currentIndex >= 0 && treeView.currentIndex < sidebar.backend.visibleTreeModel.length) {
                var item = sidebar.backend.visibleTreeModel[treeView.currentIndex];
                if (item && !item.isDir && item.relPath !== sidebar.backend.currentRelPath)
                    sidebar.backend.loadNote(item.relPath);

            }
        }
    }

    // Поиск + Свернуть/Развернуть все папки
    Rectangle {
        Layout.fillWidth: true
        height: 28
        radius: Theme.cornerRadius * 0.75
        color: Theme.surfaceContainerHigh

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.spacingXS + 2
            anchors.rightMargin: Theme.spacingXS
            spacing: 2

            DIcon {
                name: "search"
                size: 13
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
                onTextChanged: {
                    if (sidebar.backend.searchQuery !== text) {
                        sidebar.backend.searchQuery = text;
                        sidebar.backend.refreshTree();
                    }
                }
                Keys.onDownPressed: {
                    treeView.forceActiveFocus();
                    if (treeView.count > 0 && treeView.currentIndex < 0)
                        treeView.currentIndex = 0;

                }
                Keys.onReturnPressed: {
                    if (treeView.count > 0) {
                        treeView.currentIndex = 0;
                        var first = sidebar.backend.visibleTreeModel[0];
                        if (first && !first.isDir)
                            sidebar.openNoteInEditor(first.relPath, false);
                        else
                            treeView.forceActiveFocus();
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
                width: 18
                height: 18
                radius: 4
                color: clearSearchMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 12
                    color: Theme.surfaceVariantText
                }

                MouseArea {
                    id: clearSearchMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        searchInput.text = "";
                        sidebar.backend.searchQuery = "";
                        sidebar.backend.refreshTree();
                    }
                }

            }

            Rectangle {
                width: 20
                height: 20
                radius: 4
                color: collapseAllMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: sidebar.backend.hasAnyExpandedDir ? "unfold_less" : "unfold_more"
                    size: 14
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

    // Поле создания файла или папки + кнопки
    Rectangle {
        Layout.fillWidth: true
        height: 28
        radius: Theme.cornerRadius * 0.75
        color: Theme.surfaceContainerHigh

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.spacingXS + 2
            anchors.rightMargin: Theme.spacingXS
            spacing: 2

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
                width: 20
                height: 20
                radius: 4
                color: mkdirBtnMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: "create_new_folder"
                    size: 13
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
                width: 20
                height: 20
                radius: 4
                color: rmdirBtnMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: "folder_delete"
                    size: 13
                    color: Theme.error
                }

                MouseArea {
                    id: rmdirBtnMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sidebar.backend.askDeleteFolder()
                }

            }

        }

    }

    // Дерево файлов и папок
    ListView {
        id: treeView

        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 2
        focus: true
        keyNavigationEnabled: true
        model: sidebar.backend.visibleTreeModel
        highlightFollowsCurrentItem: true
        onCurrentIndexChanged: {
            if (!sidebar.backend.programmaticTreeSync && activeFocus && currentIndex >= 0 && currentIndex < sidebar.backend.visibleTreeModel.length) {
                var item = sidebar.backend.visibleTreeModel[currentIndex];
                if (item && !item.isDir)
                    navPreviewTimer.restart();

            }
        }
        Keys.onUpPressed: decrementCurrentIndex()
        Keys.onDownPressed: incrementCurrentIndex()
        Keys.onPressed: function(event) {
            var item = (currentIndex >= 0 && currentIndex < sidebar.backend.visibleTreeModel.length) ? sidebar.backend.visibleTreeModel[currentIndex] : null;
            if (event.key === Qt.Key_J) {
                incrementCurrentIndex();
                event.accepted = true;
            } else if (event.key === Qt.Key_K) {
                decrementCurrentIndex();
                event.accepted = true;
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                if (item && item.isDir && !sidebar.backend.collapsedDirs[item.relPath]) {
                    sidebar.backend.toggleDirCollapse(item.relPath);
                } else if (sidebar.backend.selectedDir !== "") {
                    var idx = sidebar.backend.selectedDir.lastIndexOf("/");
                    sidebar.backend.selectedDir = idx > 0 ? sidebar.backend.selectedDir.slice(0, idx) : "";
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                if (item && item.isDir && sidebar.backend.collapsedDirs[item.relPath])
                    sidebar.backend.toggleDirCollapse(item.relPath);

                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (item) {
                    if (item.isDir) {
                        sidebar.backend.selectedDir = (sidebar.backend.selectedDir === item.relPath) ? "" : item.relPath;
                        sidebar.backend.toggleDirCollapse(item.relPath);
                    } else {
                        sidebar.openNoteInEditor(item.relPath, !!(event.modifiers & Qt.ShiftModifier));
                    }
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_Backspace) {
                if (sidebar.backend.selectedDir !== "") {
                    var bIdx = sidebar.backend.selectedDir.lastIndexOf("/");
                    sidebar.backend.selectedDir = bIdx > 0 ? sidebar.backend.selectedDir.slice(0, bIdx) : "";
                    event.accepted = true;
                }
            }
        }

        highlight: Rectangle {
            radius: Theme.cornerRadius * 0.75
            color: Qt.rgba(1, 1, 1, 0.04)
            border.color: treeView.activeFocus ? Theme.primary : "transparent"
            border.width: 1
        }

        delegate: Rectangle {
            required property var modelData
            required property int index
            readonly property bool isNoteSelected: !modelData.isDir && modelData.relPath === sidebar.backend.currentRelPath
            readonly property bool isDirSelected: modelData.isDir && modelData.relPath === sidebar.backend.selectedDir
            readonly property bool isDirCollapsed: modelData.isDir && !!sidebar.backend.collapsedDirs[modelData.relPath]
            readonly property bool isNorgFile: !modelData.isDir && modelData.relPath.toLowerCase().endsWith(".norg")
            readonly property bool isFlashing: sidebar.treeFlashActive && (isNoteSelected || isDirSelected || index === treeView.currentIndex)

            width: ListView.view.width
            height: sidebar.backend.wrapTreeNames ? Math.max(26, nodeLabel.implicitHeight + 8) : 26
            radius: Theme.cornerRadius * 0.75
            color: isFlashing ? Theme.primary : ((isNoteSelected || isDirSelected) ? Theme.surfaceContainerHighest : (nodeMouse.containsMouse ? Theme.surfaceContainerHigh : "transparent"))

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 4 + (modelData.depth * 12)
                anchors.rightMargin: Theme.spacingXS
                spacing: 3

                Item {
                    Layout.alignment: sidebar.backend.wrapTreeNames ? Qt.AlignTop : Qt.AlignVCenter
                    Layout.topMargin: sidebar.backend.wrapTreeNames ? 3 : 0
                    width: 14
                    height: 20

                    DIcon {
                        visible: modelData.isDir
                        anchors.centerIn: parent
                        name: isDirCollapsed ? "chevron_right" : "expand_more"
                        size: 13
                        color: isFlashing ? Theme.onPrimary : Theme.surfaceVariantText
                    }

                    MouseArea {
                        visible: modelData.isDir
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sidebar.backend.toggleDirCollapse(modelData.relPath)
                    }

                }

                DIcon {
                    Layout.alignment: sidebar.backend.wrapTreeNames ? Qt.AlignTop : Qt.AlignVCenter
                    Layout.topMargin: sidebar.backend.wrapTreeNames ? 6 : 0
                    name: modelData.isDir ? (isDirCollapsed ? "folder" : "folder_open") : "article"
                    size: 13
                    color: isFlashing ? Theme.onPrimary : (modelData.isDir ? Theme.primary : (isNoteSelected ? Theme.primary : (isNorgFile ? "#bb9af7" : Theme.surfaceVariantText)))
                }

                StyledText {
                    id: nodeLabel

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    text: modelData.name
                    font.pixelSize: Theme.fontSizeSmall - 1
                    font.weight: modelData.isDir ? Font.Medium : Font.Normal
                    color: isFlashing ? Theme.onPrimary : ((isNoteSelected || isDirSelected) ? Theme.surfaceText : Theme.surfaceVariantText)
                    wrapMode: sidebar.backend.wrapTreeNames ? Text.WordWrap : Text.NoWrap
                    maximumLineCount: sidebar.backend.wrapTreeNames ? 4 : 1
                    elide: sidebar.backend.wrapTreeNames ? Text.ElideNone : Text.ElideRight
                }

            }

            MouseArea {
                id: nodeMouse

                anchors.fill: parent
                anchors.leftMargin: modelData.isDir ? 18 : 0
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: function(mouse) {
                    if (!modelData.isDir && (mouse.modifiers & Qt.ControlModifier)) {
                        sidebar.insertLinkRequested(modelData.relPath);
                        return ;
                    }
                    sidebar.backend.programmaticTreeSync = true;
                    treeView.currentIndex = index;
                    sidebar.backend.programmaticTreeSync = false;
                    treeView.forceActiveFocus();
                    if (modelData.isDir)
                        sidebar.backend.selectedDir = (sidebar.backend.selectedDir === modelData.relPath) ? "" : modelData.relPath;
                    else
                        sidebar.backend.loadNote(modelData.relPath);
                }
                onDoubleClicked: function(mouse) {
                    if (mouse.modifiers & Qt.ControlModifier)
                        return ;

                    if (modelData.isDir)
                        sidebar.backend.toggleDirCollapse(modelData.relPath);
                    else
                        sidebar.openNoteInEditor(modelData.relPath, true);
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: 220
                }

            }

        }

    }

    // Облако тегов (в нижней части боковой панели)
    Rectangle {
        visible: sidebar.backend.tagsModel.length > 0
        Layout.fillWidth: true
        height: 1
        color: Theme.outlineVariant
        opacity: 0.4
    }

    Flickable {
        visible: sidebar.backend.tagsModel.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(68, tagFlow.implicitHeight)
        clip: true
        contentWidth: width
        contentHeight: tagFlow.implicitHeight

        Flow {
            id: tagFlow

            width: parent.width
            spacing: 4

            Repeater {
                model: sidebar.backend.tagsModel

                Rectangle {
                    required property var modelData
                    readonly property bool isActiveTag: sidebar.backend.searchQuery.toLowerCase() === modelData.tag.toLowerCase()

                    height: 20
                    width: tagLabel.implicitWidth + 10
                    radius: Theme.cornerRadius * 0.5
                    color: isActiveTag ? Theme.primary : (tagMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)

                    StyledText {
                        id: tagLabel

                        anchors.centerIn: parent
                        text: modelData.tag
                        font.pixelSize: Theme.fontSizeSmall - 3
                        color: isActiveTag ? Theme.onPrimary : Theme.surfaceVariantText
                    }

                    MouseArea {
                        id: tagMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var nextQ = isActiveTag ? "" : modelData.tag;
                            searchInput.text = nextQ;
                            sidebar.backend.searchQuery = nextQ;
                            sidebar.backend.refreshTree();
                        }
                    }

                }

            }

        }

    }

}

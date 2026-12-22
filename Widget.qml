import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Widgets

PluginComponent {
    id: root

    property alias backend: vaultBackend
    property bool panelVisible: false
    property bool settingsOpen: false
    property bool sidebarVisible: true
    property bool expandedWidthMode: false
    property bool pendingEditorFocus: false
    property bool commandsMenuOpen: false
    property bool previewMode: false
    property bool initialPreviewApplied: false
    property bool activeWindowMode: false
    readonly property int activePanelWidth: {
        var scrW = (Quickshell.screens && Quickshell.screens.length > 0) ? Quickshell.screens[0].width : 1920;
        var baseW = root.activeWindowMode ? root.backend.windowWidth : root.backend.panelWidth;
        return expandedWidthMode ? Math.max(baseW, Math.floor(scrW * 0.8)) : baseW;
    }

    function applyPreferredPreviewMode() {
        if (root.backend.startInPreview)
            root.previewMode = true;
        else
            root.previewMode = root.backend.savedLastPreviewMode;
    }

    function toggleExpandedWidth() {
        expandedWidthMode = !expandedWidthMode;
    }

    function toggleWindowMode() {
        root.backend.updateSetting("windowMode", !root.activeWindowMode);
    }

    function togglePreview() {
        if (root.settingsOpen || root.backend.currentRelPath === "")
            return ;

        root.previewMode = !root.previewMode;
        root.backend.updateSetting("lastPreviewMode", root.previewMode);
        if (panelLoader.item && panelLoader.item.cardItem)
            Qt.callLater(function() {
            panelLoader.item.cardItem.focusEditor(false);
        });

    }

    function togglePanel() {
        panelVisible = !panelVisible;
    }

    function openPanel() {
        panelVisible = true;
    }

    function closePanel() {
        panelVisible = false;
    }

    function toggleSidebar() {
        sidebarVisible = !sidebarVisible;
        if (panelLoader.item && panelLoader.item.cardItem) {
            if (sidebarVisible)
                Qt.callLater(panelLoader.item.cardItem.focusTree);
            else
                Qt.callLater(function() {
                panelLoader.item.cardItem.focusEditor(false);
            });
        }
    }

    function triggerQuickNote() {
        settingsOpen = false;
        root.previewMode = false;
        root.backend.updateSetting("lastPreviewMode", false);
        root.pendingEditorFocus = true;
        root.backend.createQuickNote();
    }

    Component.onCompleted: {
        activeWindowMode = root.backend.windowMode;
        root.backend.refreshTree();
    }
    onPanelVisibleChanged: {
        if (panelVisible) {
            root.activeWindowMode = root.backend.windowMode;
            root.commandsMenuOpen = false;
            root.backend.moveVisible = false;
            root.backend.renameVisible = false;
            root.backend.confirmDeleteVisible = false;
            if (!root.initialPreviewApplied) {
                root.initialPreviewApplied = true;
                root.applyPreferredPreviewMode();
            } else if (root.backend.startInPreview) {
                root.previewMode = true;
            }
            root.backend.refreshTree();
        }
    }
    pillClickAction: () => {
        root.togglePanel();
    }

    Connections {
        function onWindowModeChanged() {
            if (root.activeWindowMode === root.backend.windowMode)
                return ;

            if (root.panelVisible) {
                root.panelVisible = false;
                modeSwitchTimer.restart();
            } else {
                root.activeWindowMode = root.backend.windowMode;
            }
        }

        target: root.backend
    }

    Timer {
        id: modeSwitchTimer

        interval: 80
        repeat: false
        onTriggered: {
            root.activeWindowMode = root.backend.windowMode;
            root.panelVisible = true;
        }
    }

    IpcHandler {
        function toggle() {
            root.togglePanel();
        }

        function open() {
            root.openPanel();
        }

        function close() {
            root.closePanel();
        }

        function toggleSidebar() {
            root.toggleSidebar();
        }

        function quickNote() {
            root.panelVisible = true;
            Qt.callLater(function() {
                root.triggerQuickNote();
            });
        }

        target: "dankNotes"
    }

    VaultBackend {
        id: vaultBackend

        pluginRoot: root
        onNoteLoaded: function(relPath) {
            if (root.pendingEditorFocus) {
                root.pendingEditorFocus = false;
                root.previewMode = false;
                root.backend.updateSetting("lastPreviewMode", false);
                if (panelLoader.item && panelLoader.item.cardItem)
                    panelLoader.item.cardItem.focusEditor(false);

            } else if (root.backend.startInPreview) {
                root.previewMode = true;
            }
        }
        onNoteCreated: function(relPath) {
            root.settingsOpen = false;
            root.pendingEditorFocus = false;
            root.previewMode = false;
            root.backend.updateSetting("lastPreviewMode", false);
            if (panelLoader.item && panelLoader.item.cardItem)
                panelLoader.item.cardItem.focusEditor(true);

        }
        onTreeSynced: function(index) {
            if (panelLoader.item && panelLoader.item.cardItem) {
                panelLoader.item.cardItem.selectTreeIndex(index);
                if (!root.pendingEditorFocus && !root.settingsOpen && root.sidebarVisible)
                    panelLoader.item.cardItem.focusTree();

            }
        }
        onRenameRequested: function(initialText, selectStart) {
            if (panelLoader.item && panelLoader.item.cardItem)
                panelLoader.item.cardItem.startRenameUI(initialText, selectStart);

        }
    }

    Loader {
        id: panelLoader

        active: root.panelVisible
        sourceComponent: root.activeWindowMode ? windowModeComponent : drawerModeComponent
    }

    // Режим 1: Выезжающая боковая панель (wlr-layer-shell)
    Component {
        id: drawerModeComponent

        PanelWindow {
            id: drawerWin

            property alias cardItem: drawerCardLoader.item

            visible: true
            screen: (Quickshell.screens && Quickshell.screens.length > 0) ? Quickshell.screens[0] : null
            width: root.activePanelWidth
            implicitWidth: root.activePanelWidth
            color: "transparent"
            WlrLayershell.namespace: "dank-notes-drawer"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            exclusionMode: root.backend.shiftFocusedWindow ? ExclusionMode.Auto : ExclusionMode.Ignore
            Component.onCompleted: {
                width = root.activePanelWidth;
                drawerWin.requestActivate();
                root.backend.refreshTree();
            }
            Component.onDestruction: root.backend.flushOnClose()

            Connections {
                function onActivePanelWidthChanged() {
                    drawerWin.implicitWidth = root.activePanelWidth;
                    drawerWin.width = root.activePanelWidth;
                }

                target: root
            }

            anchors {
                top: true
                bottom: true
                left: root.backend.panelSide === "left"
                right: root.backend.panelSide !== "left"
            }

            Loader {
                id: drawerCardLoader

                anchors.fill: parent
                sourceComponent: notesCardComponent
            }

        }

    }

    // Режим 2: Отдельное окно композитора (штатный DFloatingWindow из DMS)
    Component {
        id: windowModeComponent

        DFloatingWindow {
            id: normalWin

            property alias cardItem: normalCardLoader.item
            property int lastValidW: root.backend.windowWidth
            property int lastValidH: root.backend.windowHeight

            function persistWindowSize() {
                if (root.expandedWidthMode || normalWin.maximized)
                    return ;

                var w = lastValidW;
                var h = lastValidH;
                if (w >= 460 && w <= 1600 && w !== root.backend.windowWidth)
                    root.backend.updateSetting("windowWidth", w);

                if (h >= 380 && h <= 1600 && h !== root.backend.windowHeight)
                    root.backend.updateSetting("windowHeight", h);

            }

            visible: true
            title: "DankNotes"
            surfaceColor: Theme.surfaceContainer
            minimumSize: fittedMinimumSize(460, 380)
            implicitWidth: fittedWidth(root.backend.windowWidth)
            implicitHeight: fittedHeight(root.backend.windowHeight)
            onWidthChanged: {
                if (!root.expandedWidthMode && !normalWin.maximized && width >= 460 && width <= 1600) {
                    lastValidW = Math.round(width);
                    saveGeomTimer.restart();
                }
            }
            onHeightChanged: {
                if (!root.expandedWidthMode && !normalWin.maximized && height >= 380 && height <= 1600) {
                    lastValidH = Math.round(height);
                    saveGeomTimer.restart();
                }
            }
            onClosed: root.closePanel()
            Component.onCompleted: {
                normalWin.maximized = root.expandedWidthMode;
                normalWin.requestActivate();
                root.backend.refreshTree();
            }
            Component.onDestruction: {
                saveGeomTimer.stop();
                normalWin.persistWindowSize();
                root.backend.flushOnClose();
            }

            Timer {
                id: saveGeomTimer

                interval: 500
                repeat: false
                onTriggered: normalWin.persistWindowSize()
            }

            Connections {
                function onExpandedWidthModeChanged() {
                    normalWin.maximized = root.expandedWidthMode;
                }

                target: root
            }

            FloatingWindowControls {
                id: windowControls

                targetWindow: normalWin
            }

            Loader {
                id: normalCardLoader

                anchors.fill: parent
                sourceComponent: notesCardComponent
            }

        }

    }

    // Общий интерфейс карточки для обоих режимов
    Component {
        id: notesCardComponent

        Rectangle {
            id: card

            property bool wasWindowActive: false
            readonly property bool isWindowActive: Window.active
            property bool findInNoteOpen: false
            property bool pathCopiedHint: false

            signal openFindRequested()
            signal closeFindRequested()

            function copyFullNotePath() {
                var base = root.backend.vaultPath || "";
                if (base.endsWith("/"))
                    base = base.slice(0, -1);

                var fullPath = root.backend.currentRelPath !== "" ? (base + "/" + root.backend.currentRelPath) : base;
                if (fullPath === "")
                    return ;

                Quickshell.clipboardText = fullPath;
                card.pathCopiedHint = true;
                copiedHintTimer.restart();
            }

            function focusEditor(moveToEnd) {
                if (editorAreaItem)
                    editorAreaItem.focusActiveArea(moveToEnd);

            }

            function focusTree() {
                if (sidebarItem && root.sidebarVisible)
                    sidebarItem.focusTree();

            }

            function selectTreeIndex(idx) {
                if (sidebarItem)
                    sidebarItem.selectTreeIndex(idx);

            }

            function stepTreeNext() {
                if (sidebarItem && root.sidebarVisible)
                    sidebarItem.selectNextItem();

            }

            function stepTreePrev() {
                if (sidebarItem && root.sidebarVisible)
                    sidebarItem.selectPrevItem();

            }

            function startRenameUI(initialText, selectStart) {
                renameInput.text = initialText;
                renameInput.forceActiveFocus();
                renameInput.select(selectStart, initialText.length);
            }

            anchors.fill: parent
            anchors.margins: root.activeWindowMode ? 0 : Theme.spacingM
            radius: Theme.cornerRadius * 1.25
            color: Theme.surfaceContainer
            border.color: Theme.outlineVariant
            border.width: 1
            focus: true
            onIsWindowActiveChanged: {
                if (isWindowActive) {
                    wasWindowActive = true;
                    focusLostTimer.stop();
                } else if (wasWindowActive && !root.activeWindowMode && root.backend.closeOnFocusLost) {
                    focusLostTimer.restart();
                }
            }
            Component.onCompleted: {
                Qt.callLater(function() {
                    if (!root.settingsOpen && root.sidebarVisible)
                        card.focusTree();

                });
            }
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                    if (root.commandsMenuOpen) {
                        root.commandsMenuOpen = false;
                    } else if (card.findInNoteOpen) {
                        card.closeFindRequested();
                    } else if (root.backend.moveVisible) {
                        root.backend.moveVisible = false;
                        Qt.callLater(card.focusTree);
                    } else if (root.backend.renameVisible) {
                        root.backend.renameVisible = false;
                        Qt.callLater(card.focusTree);
                    } else if (root.backend.confirmDeleteVisible) {
                        root.backend.confirmDeleteVisible = false;
                        Qt.callLater(card.focusTree);
                    } else if (root.settingsOpen) {
                        root.settingsOpen = false;
                        Qt.callLater(card.focusTree);
                    } else if (root.sidebarVisible) {
                        card.focusTree();
                    }
                    event.accepted = true;
                } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.backend.confirmDeleteVisible) {
                    root.backend.executeConfirmedDelete();
                    Qt.callLater(card.focusTree);
                    event.accepted = true;
                }
            }

            Timer {
                id: copiedHintTimer

                interval: 1500
                repeat: false
                onTriggered: card.pathCopiedHint = false
            }

            Timer {
                id: focusLostTimer

                interval: 150
                repeat: false
                onTriggered: {
                    if (!card.isWindowActive && !root.activeWindowMode && root.backend.closeOnFocusLost)
                        root.closePanel();

                }
            }

            Shortcut {
                sequence: "Ctrl+F"
                context: Qt.WindowShortcut
                onActivated: {
                    if (!root.settingsOpen && root.backend.currentRelPath !== "")
                        card.openFindRequested();

                }
            }

            Shortcut {
                sequence: "Ctrl+Right"
                context: Qt.WindowShortcut
                onActivated: {
                    if (!root.settingsOpen && root.backend.currentRelPath !== "")
                        card.focusEditor(false);

                }
            }

            Shortcut {
                sequence: "Ctrl+Left"
                context: Qt.WindowShortcut
                onActivated: {
                    if (!root.settingsOpen) {
                        root.sidebarVisible = true;
                        Qt.callLater(card.focusTree);
                    }
                }
            }

            Shortcut {
                sequence: "Ctrl+M"
                context: Qt.WindowShortcut
                onActivated: root.toggleExpandedWidth()
            }

            Shortcut {
                sequence: "Ctrl+Shift+M"
                context: Qt.WindowShortcut
                onActivated: {
                    if (!root.settingsOpen) {
                        var focusedItem = sidebarItem ? sidebarItem.focusedTreeItem : null;
                        root.backend.prepareMove(focusedItem);
                    }
                }
            }

            Shortcut {
                sequence: "Ctrl+Shift+Delete"
                context: Qt.WindowShortcut
                onActivated: {
                    if (!root.settingsOpen && root.backend.currentRelPath !== "") {
                        root.backend.askDeleteNote();
                        card.forceActiveFocus();
                    }
                }
            }

            Shortcut {
                sequence: "Ctrl+B"
                context: Qt.WindowShortcut
                onActivated: {
                    root.settingsOpen = false;
                    root.sidebarVisible = true;
                    Qt.callLater(function() {
                        if (sidebarItem)
                            sidebarItem.focusSearch();

                    });
                }
            }

            Shortcut {
                sequence: "Ctrl+N"
                context: Qt.WindowShortcut
                onActivated: {
                    root.settingsOpen = false;
                    root.sidebarVisible = true;
                    Qt.callLater(function() {
                        if (sidebarItem)
                            sidebarItem.focusNewNote();

                    });
                }
            }

            Shortcut {
                sequence: "Ctrl+Shift+N"
                context: Qt.WindowShortcut
                onActivated: root.triggerQuickNote()
            }

            Shortcut {
                sequence: "Ctrl+Tab"
                context: Qt.WindowShortcut
                onActivated: root.toggleSidebar()
            }

            Shortcut {
                sequence: "Alt+B"
                context: Qt.WindowShortcut
                onActivated: root.toggleSidebar()
            }

            Shortcut {
                sequence: "Ctrl+1"
                context: Qt.WindowShortcut
                onActivated: {
                    root.settingsOpen = false;
                    root.sidebarVisible = true;
                    Qt.callLater(card.focusTree);
                }
            }

            Shortcut {
                sequence: "Ctrl+S"
                context: Qt.WindowShortcut
                onActivated: root.backend.saveCurrentNote()
            }

            Shortcut {
                sequence: "Ctrl+E"
                context: Qt.WindowShortcut
                onActivated: root.togglePreview()
            }

            Shortcut {
                sequence: "Insert"
                context: Qt.WindowShortcut
                onActivated: {
                    if (!root.settingsOpen && root.backend.currentRelPath !== "") {
                        if (editorAreaItem)
                            editorAreaItem.linkPopupVisible = false;

                        root.togglePreview();
                    }
                }
            }

            Shortcut {
                sequence: "Alt+Left"
                context: Qt.WindowShortcut
                onActivated: root.backend.goBack()
            }

            Shortcut {
                sequence: "F2"
                context: Qt.WindowShortcut
                onActivated: {
                    if (!root.settingsOpen) {
                        var focusedItem = sidebarItem ? sidebarItem.focusedTreeItem : null;
                        root.backend.prepareRename(focusedItem);
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.BackButton
                onPressed: function(mouse) {
                    if (mouse.button === Qt.BackButton) {
                        root.backend.goBack();
                        mouse.accepted = true;
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacingM
                spacing: Theme.spacingS

                // 1. ВЕРХНЯЯ ШАПКА (Header)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacingS

                    // Кнопка «Назад» по истории навигации (Alt+Left)
                    Rectangle {
                        visible: !root.settingsOpen && root.backend.navHistory.length > 0
                        width: 28
                        height: 28
                        radius: Theme.cornerRadius * 0.75
                        color: backNavMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh

                        DIcon {
                            anchors.centerIn: parent
                            name: "arrow_back"
                            size: 15
                            color: Theme.surfaceText
                        }

                        MouseArea {
                            id: backNavMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.backend.goBack()
                        }

                    }

                    // Кнопка скрытия/показа левой панели (Ctrl+Tab / Alt+B)
                    Rectangle {
                        visible: !root.settingsOpen
                        width: 28
                        height: 28
                        radius: Theme.cornerRadius * 0.75
                        color: toggleSideMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh

                        DIcon {
                            anchors.centerIn: parent
                            name: "dock_to_left"
                            size: 15
                            color: root.sidebarVisible ? Theme.primary : Theme.surfaceVariantText
                        }

                        MouseArea {
                            id: toggleSideMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleSidebar()
                        }

                    }

                    // Быстрая заметка (Ctrl+Shift+N)
                    Rectangle {
                        visible: !root.settingsOpen
                        width: 28
                        height: 28
                        radius: Theme.cornerRadius * 0.75
                        color: quickNoteMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh

                        DIcon {
                            anchors.centerIn: parent
                            name: "note_add"
                            size: 15
                            color: Theme.primary
                        }

                        MouseArea {
                            id: quickNoteMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.triggerQuickNote()
                        }

                    }

                    // Переименовать (F2)
                    Rectangle {
                        visible: !root.settingsOpen && root.backend.currentRelPath !== ""
                        width: 28
                        height: 28
                        radius: Theme.cornerRadius * 0.75
                        color: renameBtnMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh

                        DIcon {
                            anchors.centerIn: parent
                            name: "drive_file_rename_outline"
                            size: 15
                            color: Theme.surfaceText
                        }

                        MouseArea {
                            id: renameBtnMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.backend.prepareRename(null)
                        }

                    }

                    // Переместить в другую папку (Ctrl+Shift+M)
                    Rectangle {
                        visible: !root.settingsOpen && root.backend.currentRelPath !== ""
                        width: 28
                        height: 28
                        radius: Theme.cornerRadius * 0.75
                        color: root.backend.moveVisible ? Theme.primary : (moveBtnMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)

                        DIcon {
                            anchors.centerIn: parent
                            name: "drive_file_move"
                            size: 15
                            color: root.backend.moveVisible ? Theme.onPrimary : Theme.surfaceText
                        }

                        MouseArea {
                            id: moveBtnMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.backend.moveVisible)
                                    root.backend.moveVisible = false;
                                else
                                    root.backend.prepareMove(null);
                            }
                        }

                    }

                    // Удалить текущую заметку (Ctrl+Shift+Delete)
                    Rectangle {
                        visible: !root.settingsOpen && root.backend.currentRelPath !== ""
                        width: 28
                        height: 28
                        radius: Theme.cornerRadius * 0.75
                        color: delBtnMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh

                        DIcon {
                            anchors.centerIn: parent
                            name: "delete_outline"
                            size: 15
                            color: Theme.error
                        }

                        MouseArea {
                            id: delBtnMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.backend.askDeleteNote();
                                card.forceActiveFocus();
                            }
                        }

                    }

                    // Заголовок текущей заметки или экрана настроек (двойной клик копирует полный путь)
                    StyledText {
                        Layout.fillWidth: true
                        Layout.leftMargin: Theme.spacingXS
                        text: root.settingsOpen ? "Настройки DankNotes" : (root.backend.currentTitle || "Выберите или создайте заметку")
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.DemiBold
                        color: Theme.surfaceText
                        elide: Text.ElideRight

                        MouseArea {
                            anchors.fill: parent
                            enabled: !root.settingsOpen && root.backend.currentRelPath !== ""
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onDoubleClicked: card.copyFullNotePath()
                        }

                    }

                    // Кнопка Поиск внутри заметки (Ctrl+F)
                    Rectangle {
                        visible: !root.settingsOpen && root.backend.currentRelPath !== ""
                        width: 28
                        height: 28
                        radius: Theme.cornerRadius * 0.75
                        color: card.findInNoteOpen ? Theme.primary : (findInNoteMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)

                        DIcon {
                            anchors.centerIn: parent
                            name: "find_in_page"
                            size: 15
                            color: card.findInNoteOpen ? Theme.onPrimary : Theme.surfaceText
                        }

                        MouseArea {
                            id: findInNoteMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (card.findInNoteOpen)
                                    card.closeFindRequested();
                                else
                                    card.openFindRequested();
                            }
                        }

                    }

                    // Кнопка Предпросмотр (Ctrl+E / Insert)
                    Rectangle {
                        visible: !root.settingsOpen && root.backend.currentRelPath !== ""
                        width: 28
                        height: 28
                        radius: Theme.cornerRadius * 0.75
                        color: root.previewMode ? Theme.primary : (previewBtnMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)

                        DIcon {
                            anchors.centerIn: parent
                            name: root.previewMode ? "edit" : "visibility"
                            size: 15
                            color: root.previewMode ? Theme.onPrimary : Theme.surfaceText
                        }

                        MouseArea {
                            id: previewBtnMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePreview()
                        }

                    }

                    // Кнопка Открыть как окно / Вернуть в панель
                    Rectangle {
                        visible: !root.settingsOpen
                        width: 28
                        height: 28
                        radius: Theme.cornerRadius * 0.75
                        color: popoutBtnMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh

                        DIcon {
                            anchors.centerIn: parent
                            name: root.activeWindowMode ? "dock_to_right" : "open_in_new"
                            size: 15
                            color: Theme.surfaceText
                        }

                        MouseArea {
                            id: popoutBtnMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleWindowMode()
                        }

                    }

                    // Кнопка Расширить вид (Ctrl+M)
                    Rectangle {
                        visible: !root.settingsOpen
                        width: 28
                        height: 28
                        radius: Theme.cornerRadius * 0.75
                        color: root.expandedWidthMode ? Theme.primary : (expandBtnMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)

                        DIcon {
                            anchors.centerIn: parent
                            name: root.expandedWidthMode ? "close_fullscreen" : "open_in_full"
                            size: 15
                            color: root.expandedWidthMode ? Theme.onPrimary : Theme.surfaceText
                        }

                        MouseArea {
                            id: expandBtnMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleExpandedWidth()
                        }

                    }

                    // Закрыть панель
                    Rectangle {
                        width: 28
                        height: 28
                        radius: Theme.cornerRadius * 0.75
                        color: closeBtnMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh

                        DIcon {
                            anchors.centerIn: parent
                            name: "close"
                            size: 15
                            color: Theme.surfaceText
                        }

                        MouseArea {
                            id: closeBtnMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.closePanel()
                        }

                    }

                }

                // 2. ИНЛАЙН-ПАНЕЛЬ ПЕРЕИМЕНОВАНИЯ (F2)
                Rectangle {
                    visible: root.backend.renameVisible && !root.settingsOpen
                    Layout.fillWidth: true
                    height: 36
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh
                    border.color: Theme.primary
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spacingS
                        anchors.rightMargin: Theme.spacingS
                        spacing: Theme.spacingS

                        DIcon {
                            name: "edit"
                            size: 14
                            color: Theme.primary
                        }

                        TextInput {
                            id: renameInput

                            Layout.fillWidth: true
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeSmall
                            clip: true
                            onAccepted: root.backend.executeRename(text)
                            Keys.onEscapePressed: {
                                root.backend.renameVisible = false;
                                Qt.callLater(card.focusTree);
                            }
                        }

                        Rectangle {
                            width: 64
                            height: 24
                            radius: Theme.cornerRadius * 0.6
                            color: Theme.primary

                            StyledText {
                                anchors.centerIn: parent
                                text: "ОК"
                                font.pixelSize: Theme.fontSizeSmall - 1
                                font.weight: Font.Medium
                                color: Theme.onPrimary
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.backend.executeRename(renameInput.text)
                            }

                        }

                        Rectangle {
                            width: 64
                            height: 24
                            radius: Theme.cornerRadius * 0.6
                            color: Theme.surfaceContainerHighest

                            StyledText {
                                anchors.centerIn: parent
                                text: "Отмена"
                                font.pixelSize: Theme.fontSizeSmall - 1
                                color: Theme.surfaceText
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.backend.renameVisible = false;
                                    Qt.callLater(card.focusTree);
                                }
                            }

                        }

                    }

                }

                // 2.5 ИНЛАЙН-ПАНЕЛЬ ПЕРЕМЕЩЕНИЯ В ПАПКУ
                Rectangle {
                    visible: root.backend.moveVisible === true && !root.settingsOpen
                    Layout.fillWidth: true
                    height: 36
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh
                    border.color: Theme.primary
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spacingS
                        anchors.rightMargin: Theme.spacingS
                        spacing: Theme.spacingS

                        DIcon {
                            name: "drive_file_move"
                            size: 14
                            color: Theme.primary
                        }

                        StyledText {
                            text: "Переместить в:"
                            font.pixelSize: Theme.fontSizeSmall - 1
                            color: Theme.surfaceVariantText
                        }

                        Flickable {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            contentWidth: moveDirsRow.implicitWidth
                            contentHeight: height

                            Row {
                                id: moveDirsRow

                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Repeater {
                                    model: root.backend.availableDirs

                                    Rectangle {
                                        required property string modelData

                                        height: 22
                                        width: moveDirLabel.implicitWidth + 14
                                        radius: Theme.cornerRadius * 0.6
                                        color: moveDirMouse.containsMouse ? Theme.primary : Theme.surfaceContainerHighest

                                        StyledText {
                                            id: moveDirLabel

                                            anchors.centerIn: parent
                                            text: modelData === "" ? "/ (корень)" : ("/" + modelData)
                                            font.pixelSize: Theme.fontSizeSmall - 2
                                            color: moveDirMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                                        }

                                        MouseArea {
                                            id: moveDirMouse

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.backend.executeMoveToDir(modelData)
                                        }

                                    }

                                }

                            }

                        }

                        Rectangle {
                            width: 64
                            height: 24
                            radius: Theme.cornerRadius * 0.6
                            color: Theme.surfaceContainerHighest

                            StyledText {
                                anchors.centerIn: parent
                                text: "Отмена"
                                font.pixelSize: Theme.fontSizeSmall - 1
                                color: Theme.surfaceText
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.backend.moveVisible = false;
                                    Qt.callLater(card.focusTree);
                                }
                            }

                        }

                    }

                }

                // 3. ИНЛАЙН-ПАНЕЛЬ ПОДТВЕРЖДЕНИЯ УДАЛЕНИЯ
                Rectangle {
                    visible: root.backend.confirmDeleteVisible && !root.settingsOpen
                    Layout.fillWidth: true
                    height: 36
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh
                    border.color: Theme.error
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spacingS
                        anchors.rightMargin: Theme.spacingS
                        spacing: Theme.spacingS

                        DIcon {
                            name: "warning"
                            size: 15
                            color: Theme.error
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: "Удалить " + (root.backend.confirmDeleteType === "folder" ? "папку «" : "заметку «") + root.backend.confirmDeleteTarget + "»?"
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceText
                            elide: Text.ElideMiddle
                        }

                        Rectangle {
                            width: 72
                            height: 24
                            radius: Theme.cornerRadius * 0.6
                            color: Theme.error

                            StyledText {
                                anchors.centerIn: parent
                                text: "Удалить"
                                font.pixelSize: Theme.fontSizeSmall - 1
                                font.weight: Font.Medium
                                color: Theme.onError
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.backend.executeConfirmedDelete();
                                    Qt.callLater(card.focusTree);
                                }
                            }

                        }

                        Rectangle {
                            width: 64
                            height: 24
                            radius: Theme.cornerRadius * 0.6
                            color: Theme.surfaceContainerHighest

                            StyledText {
                                anchors.centerIn: parent
                                text: "Отмена"
                                font.pixelSize: Theme.fontSizeSmall - 1
                                color: Theme.surfaceText
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.backend.confirmDeleteVisible = false;
                                    Qt.callLater(card.focusTree);
                                }
                            }

                        }

                    }

                }

                // Разделитель
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.outlineVariant
                    opacity: 0.4
                }

                // 4. ОСНОВНАЯ РАБОЧАЯ ОБЛАСТЬ (Настройки ИЛИ Сайдбар + Редактор)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    SettingsView {
                        visible: root.settingsOpen
                        anchors.fill: parent
                        backend: root.backend
                        onCloseRequested: root.settingsOpen = false
                    }

                    RowLayout {
                        visible: !root.settingsOpen
                        anchors.fill: parent
                        spacing: Theme.spacingM

                        FileTreeSidebar {
                            id: sidebarItem

                            visible: root.sidebarVisible
                            Layout.fillWidth: false
                            Layout.preferredWidth: Math.min(root.backend.sidebarWidth, Math.max(60, card.width - 260))
                            Layout.minimumWidth: 60
                            Layout.maximumWidth: 450
                            Layout.fillHeight: true
                            backend: root.backend
                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                                    var item = sidebarItem.focusedTreeItem;
                                    if (item && item.isDir && root.backend.collapsedDirs[item.relPath])
                                        root.backend.toggleDirCollapse(item.relPath);
                                    else if (root.backend.currentRelPath !== "")
                                        card.focusEditor(false);
                                    event.accepted = true;
                                }
                            }
                            onOpenNoteInEditor: function(relPath, hideSidebar) {
                                root.pendingEditorFocus = true;
                                if (hideSidebar)
                                    root.sidebarVisible = false;

                                if (root.backend.currentRelPath === relPath) {
                                    root.pendingEditorFocus = false;
                                    root.previewMode = false;
                                    root.backend.updateSetting("lastPreviewMode", false);
                                    if (editorAreaItem)
                                        editorAreaItem.focusActiveArea(false);

                                } else {
                                    root.backend.loadNote(relPath);
                                }
                            }
                            onInsertLinkRequested: function(relPath) {
                                if (editorAreaItem)
                                    editorAreaItem.insertWikiLinkForPath(relPath);

                            }
                        }

                        Rectangle {
                            visible: root.sidebarVisible
                            width: 1
                            Layout.fillHeight: true
                            color: Theme.outlineVariant
                            opacity: 0.4
                        }
                        // Область редактора / заглушка если заметка не выбрана

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            NoteEditorArea {
                                id: editorAreaItem

                                visible: root.backend.currentRelPath !== ""
                                anchors.fill: parent
                                backend: root.backend
                                previewMode: root.previewMode
                                onSearchInVaultRequested: function(queryText) {
                                    root.settingsOpen = false;
                                    root.sidebarVisible = true;
                                    root.backend.searchQuery = queryText;
                                    root.backend.refreshTree();
                                    Qt.callLater(function() {
                                        if (sidebarItem)
                                            sidebarItem.focusSearch();

                                    });
                                }
                                onFindBarVisibleChanged: card.findInNoteOpen = findBarVisible
                                onPreviewToggleRequested: root.togglePreview()
                                onEditModeRequested: {
                                    root.previewMode = false;
                                    root.backend.updateSetting("lastPreviewMode", false);
                                    Qt.callLater(function() {
                                        editorAreaItem.focusActiveArea(false);
                                    });
                                }
                                onTreeNextRequested: card.stepTreeNext()
                                onTreePrevRequested: card.stepTreePrev()
                                onFocusTreeRequested: {
                                    root.sidebarVisible = true;
                                    Qt.callLater(card.focusTree);
                                }

                                Connections {
                                    function onOpenFindRequested() {
                                        editorAreaItem.openFindBar();
                                    }

                                    function onCloseFindRequested() {
                                        editorAreaItem.closeFindBar();
                                    }

                                    target: card
                                }

                            }

                            ColumnLayout {
                                visible: root.backend.currentRelPath === ""
                                anchors.centerIn: parent
                                spacing: Theme.spacingS

                                DIcon {
                                    Layout.alignment: Qt.AlignHCenter
                                    name: "description"
                                    size: 32
                                    color: Theme.surfaceVariantText
                                }

                                StyledText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "Нет открытой заметки"
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.surfaceVariantText
                                }

                                StyledText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "Нажмите Ctrl+N или Ctrl+Shift+N для создания"
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.surfaceVariantText
                                }

                            }

                        }

                    }

                }

                // 5. ФУТЕР: Обратные ссылки (Backlinks) + Настройки + Статистика + Скрывающееся меню команд
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.outlineVariant
                    opacity: 0.4
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacingXS

                    // Обратные ссылки (Backlinks)
                    RowLayout {
                        visible: !root.settingsOpen && root.backend.backlinksModel.length > 0
                        Layout.fillWidth: true
                        spacing: 4

                        StyledText {
                            text: "Ссылаются:"
                            font.pixelSize: Theme.fontSizeSmall - 2
                            color: Theme.surfaceVariantText
                        }

                        Flickable {
                            Layout.fillWidth: true
                            height: 22
                            clip: true
                            contentWidth: backlinksRow.implicitWidth
                            contentHeight: 22

                            Row {
                                id: backlinksRow

                                spacing: 4

                                Repeater {
                                    model: root.backend.backlinksModel

                                    Rectangle {
                                        required property var modelData

                                        height: 20
                                        width: blText.implicitWidth + 12
                                        radius: Theme.cornerRadius * 0.5
                                        color: blMouse.containsMouse ? Theme.primary : Theme.surfaceContainerHigh

                                        StyledText {
                                            id: blText

                                            anchors.centerIn: parent
                                            text: modelData.name
                                            font.pixelSize: Theme.fontSizeSmall - 2
                                            color: blMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                                        }

                                        MouseArea {
                                            id: blMouse

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.backend.loadNote(modelData.relPath)
                                        }

                                    }

                                }

                            }

                        }

                    }

                    // Нижняя строка: Кнопка настроек + Статус (двойной клик копирует полный путь) + Раскрывающееся меню команд
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spacingS

                        Rectangle {
                            width: 24
                            height: 24
                            radius: Theme.cornerRadius * 0.6
                            color: root.settingsOpen ? Theme.primary : (settingsBtnMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)

                            DIcon {
                                anchors.centerIn: parent
                                name: "settings"
                                size: 14
                                color: root.settingsOpen ? Theme.onPrimary : Theme.surfaceText
                            }

                            MouseArea {
                                id: settingsBtnMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.commandsMenuOpen = false;
                                    root.settingsOpen = !root.settingsOpen;
                                }
                            }

                        }

                        StyledText {
                            Layout.fillWidth: true
                            textFormat: Text.RichText
                            text: {
                                if (card.pathCopiedHint)
                                    return "✓ Полный путь скопирован в буфер обмена";

                                if (root.backend.currentRelPath === "")
                                    return root.backend.vaultPath;

                                var info = root.backend.currentRelPath + "  •  " + root.backend.lineCount + " стр.  •  " + root.backend.charCount + " симв.  •  ";
                                var statusHtml = root.backend.isDirty ? "● Не сохранено" : "✓ Сохранено";
                                return info + statusHtml;
                            }
                            font.pixelSize: Theme.fontSizeSmall - 2
                            color: Theme.surfaceVariantText
                            elide: Text.ElideMiddle

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onDoubleClicked: card.copyFullNotePath()
                            }

                        }
                        // Кнопка раскрывающегося меню пользовательских команд

                        Rectangle {
                            id: commandsDropdownBtn

                            visible: !root.settingsOpen && root.backend.parsedCustomScripts.length > 0
                            height: 24
                            width: cmdMenuBtnRow.implicitWidth + 14
                            radius: Theme.cornerRadius * 0.6
                            color: root.commandsMenuOpen ? Theme.primary : (cmdMenuBtnMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)

                            Row {
                                id: cmdMenuBtnRow

                                anchors.centerIn: parent
                                spacing: 4

                                StyledText {
                                    text: "Команды"
                                    font.pixelSize: Theme.fontSizeSmall - 2
                                    color: root.commandsMenuOpen ? Theme.onPrimary : Theme.surfaceText
                                }

                                DIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: root.commandsMenuOpen ? "expand_more" : "expand_less"
                                    size: 13
                                    color: root.commandsMenuOpen ? Theme.onPrimary : Theme.surfaceText
                                }

                            }

                            MouseArea {
                                id: cmdMenuBtnMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.commandsMenuOpen = !root.commandsMenuOpen
                            }

                        }

                    }

                }

            }
            // Всплывающее меню пользовательских команд (поверх контента, вне ColumnLayout)

            Rectangle {
                id: commandsPopup

                visible: !root.settingsOpen && root.commandsMenuOpen && root.backend.parsedCustomScripts.length > 0
                z: 50
                width: Math.max(190, cmdPopupCol.implicitWidth + 14)
                height: cmdPopupCol.implicitHeight + 14
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: Theme.spacingM + 10
                anchors.bottomMargin: Theme.spacingM + 44
                radius: Theme.cornerRadius
                color: Theme.surfaceContainerHighest
                border.color: Theme.primary
                border.width: 1

                Column {
                    id: cmdPopupCol

                    anchors.fill: parent
                    anchors.margins: 7
                    spacing: 4

                    Repeater {
                        model: root.backend.parsedCustomScripts

                        Rectangle {
                            required property var modelData

                            width: Math.max(176, cmdItemLabel.implicitWidth + 16)
                            height: 26
                            radius: Theme.cornerRadius * 0.6
                            color: cmdItemMouse.containsMouse ? Theme.primary : "transparent"

                            StyledText {
                                id: cmdItemLabel

                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                text: modelData.label
                                font.pixelSize: Theme.fontSizeSmall - 1
                                color: cmdItemMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                            }

                            MouseArea {
                                id: cmdItemMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.commandsMenuOpen = false;
                                    root.backend.runCustomScript(modelData.cmd);
                                }
                            }

                        }

                    }

                }

            }

        }

    }

    // Кнопка в верхней/боковой панели (Bar Pill), если виджет добавлен на бар
    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingXS

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: "edit_note"
                size: Theme.barIconSize(root.barThickness, -2)
                color: root.panelVisible ? Theme.primary : Theme.surfaceText
            }

        }

    }

    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingXS

            DIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "edit_note"
                size: Theme.barIconSize(root.barThickness, -2)
                color: root.panelVisible ? Theme.primary : Theme.surfaceText
            }

        }

    }

}

import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets

Flickable {
    id: settingsRoot

    required property var backend

    signal closeRequested()

    clip: true
    contentWidth: width
    contentHeight: settingsCol.implicitHeight + 20

    ColumnLayout {
        id: settingsCol

        width: parent.width
        spacing: Theme.spacingS

        SettingsSection {
            title: I18n.trFor("dankNotes", "General & Storage")
            iconName: "folder_open"
            expanded: true

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.spacingXS

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacingS

                    StyledText {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 44
                        text: I18n.trFor("dankNotes", "Notes vault folder (Vault)")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 56
                        text: I18n.trFor("dankNotes", "Quick note name template (Ctrl+Shift+N)")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        elide: Text.ElideRight
                    }

                    Item {
                        visible: settingsRoot.backend.vaults.length > 1
                        width: 28
                        height: 1
                    }

                }

                StyledText {
                    Layout.fillWidth: true
                    text: I18n.trFor("dankNotes", "Tokens: %Y (year), %m (month), %d (day), %H (hour), %M (min), %S (sec). Nested vaults are automatically excluded from parent trees.")
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

                Repeater {
                    model: settingsRoot.backend.vaults

                    RowLayout {
                        id: vaultRow

                        required property var modelData
                        required property int index
                        readonly property bool isDuplicatePath: {
                            var cur = pathInput.text.trim().replace(new RegExp("/+$"), "");
                            if (!cur)
                                return false;

                            var list = settingsRoot.backend.vaults;
                            for (var i = 0; i < list.length; i++) {
                                if (i !== vaultRow.index) {
                                    var other = (list[i].path || "").trim().replace(new RegExp("/+$"), "");
                                    if (other === cur)
                                        return true;

                                }
                            }
                            return false;
                        }

                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        spacing: Theme.spacingS

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 44
                            height: 34
                            radius: Theme.cornerRadius
                            color: Theme.surfaceContainer
                            border.color: vaultRow.isDuplicatePath ? Theme.error : (vaultRow.index === settingsRoot.backend.activeVaultIndex ? Theme.primary : Theme.outlineVariant)
                            border.width: 1

                            TextInput {
                                id: pathInput

                                anchors.fill: parent
                                anchors.leftMargin: Theme.spacingS + 2
                                anchors.rightMargin: Theme.spacingS + 2
                                verticalAlignment: Text.AlignVCenter
                                text: vaultRow.modelData.path
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeSmall
                                clip: true
                                onEditingFinished: {
                                    var clean = text.trim() || "~/Notes";
                                    text = clean;
                                    if (!vaultRow.isDuplicatePath && clean !== vaultRow.modelData.path) {
                                        if (vaultRow.index === settingsRoot.backend.activeVaultIndex) {
                                            if (settingsRoot.backend.isDirty && settingsRoot.backend.saveOnClose)
                                                settingsRoot.backend.saveCurrentNote();

                                            settingsRoot.backend.currentRelPath = "";
                                            settingsRoot.backend.currentTitle = "";
                                            settingsRoot.backend.currentContent = "";
                                            settingsRoot.backend.isDirty = false;
                                            settingsRoot.backend.navHistory = new Array();
                                            settingsRoot.backend.updateVaultField(vaultRow.index, "path", clean);
                                            settingsRoot.backend.initialTreeApplied = false;
                                            settingsRoot.backend.refreshTree();
                                        } else {
                                            settingsRoot.backend.updateVaultField(vaultRow.index, "path", clean);
                                        }
                                    }
                                }
                            }

                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 56
                            height: 34
                            radius: Theme.cornerRadius
                            color: Theme.surfaceContainer
                            border.color: Theme.outlineVariant
                            border.width: 1

                            TextInput {
                                id: tplInput

                                anchors.fill: parent
                                anchors.leftMargin: Theme.spacingS + 2
                                anchors.rightMargin: Theme.spacingS + 2
                                verticalAlignment: Text.AlignVCenter
                                text: vaultRow.modelData.template
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeSmall
                                clip: true
                                onEditingFinished: {
                                    var clean = text.trim() || I18n.trFor("dankNotes", "Note_%Y-%m-%d_%H-%M-%S");
                                    text = clean;
                                    settingsRoot.backend.updateVaultField(vaultRow.index, "template", clean);
                                }
                            }

                        }

                        Rectangle {
                            visible: settingsRoot.backend.vaults.length > 1
                            width: 28
                            height: 34
                            radius: Theme.cornerRadius
                            color: delVaultMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainer
                            border.color: Theme.outlineVariant
                            border.width: 1

                            DIcon {
                                anchors.centerIn: parent
                                name: "delete"
                                size: 15
                                color: delVaultMouse.containsMouse ? Theme.error : Theme.surfaceVariantText
                            }

                            MouseArea {
                                id: delVaultMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var wasActive = (vaultRow.index === settingsRoot.backend.activeVaultIndex);
                                    if (wasActive) {
                                        if (settingsRoot.backend.isDirty && settingsRoot.backend.saveOnClose)
                                            settingsRoot.backend.saveCurrentNote();

                                        settingsRoot.backend.currentRelPath = "";
                                        settingsRoot.backend.currentTitle = "";
                                        settingsRoot.backend.currentContent = "";
                                        settingsRoot.backend.isDirty = false;
                                        settingsRoot.backend.navHistory = new Array();
                                    }
                                    settingsRoot.backend.removeVault(vaultRow.index);
                                    if (wasActive) {
                                        settingsRoot.backend.initialTreeApplied = false;
                                        settingsRoot.backend.refreshTree();
                                    }
                                }
                            }

                        }

                    }

                }

                Rectangle {
                    Layout.topMargin: 4
                    height: 30
                    width: addVaultRow.implicitWidth + Theme.spacingM * 2
                    radius: Theme.cornerRadius
                    color: addVaultMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainer
                    border.color: Theme.outlineVariant
                    border.width: 1

                    RowLayout {
                        id: addVaultRow

                        anchors.centerIn: parent
                        spacing: 6

                        DIcon {
                            name: "add"
                            size: 15
                            color: Theme.primary
                        }

                        StyledText {
                            text: I18n.trFor("dankNotes", "Add vault")
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: Theme.surfaceText
                        }

                    }

                    MouseArea {
                        id: addVaultMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var nextNum = settingsRoot.backend.vaults.length + 1;
                            settingsRoot.backend.addVault("~/Notes/Vault" + nextNum, "");
                        }
                    }

                }

                ColumnLayout {
                    visible: settingsRoot.backend.vaults.length > 1
                    Layout.fillWidth: true
                    Layout.topMargin: Theme.spacingS
                    spacing: 4

                    StyledText {
                        text: I18n.trFor("dankNotes", "Multi-vault display mode")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spacingS

                        Repeater {
                            model: [{
                                "id": "pill",
                                "label": I18n.trFor("dankNotes", "Selector")
                            }, {
                                "id": "tree_roots",
                                "label": I18n.trFor("dankNotes", "Tree")
                            }]

                            Rectangle {
                                required property var modelData
                                readonly property bool isSelected: settingsRoot.backend.vaultDisplayMode === modelData.id

                                Layout.fillWidth: true
                                height: 30
                                radius: Theme.cornerRadius
                                color: isSelected ? Theme.primary : (modeMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainer)
                                border.color: isSelected ? Theme.primary : Theme.outlineVariant
                                border.width: 1

                                StyledText {
                                    anchors.centerIn: parent
                                    width: parent.width - 12
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData.label
                                    font.pixelSize: Theme.fontSizeSmall - 1
                                    font.weight: isSelected ? Font.Medium : Font.Normal
                                    color: isSelected ? Theme.onPrimary : Theme.surfaceText
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: modeMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: settingsRoot.backend.updateSetting("vaultDisplayMode", modelData.id)
                                }

                            }

                        }

                    }

                }

            }

            SettingToggle {
                title: I18n.trFor("dankNotes", "Support Neorg format (.norg)")
                description: I18n.trFor("dankNotes", "Show and create .norg files, enable Neorg markup in preview")
                checked: settingsRoot.backend.enableNorg
                onToggled: {
                    settingsRoot.backend.updateSetting("enableNorg", !settingsRoot.backend.enableNorg);
                    settingsRoot.backend.refreshTree();
                }
            }

            SettingToggle {
                title: I18n.trFor("dankNotes", "Save on close")
                description: I18n.trFor("dankNotes", "Force save note when closing the panel or switching files")
                checked: settingsRoot.backend.saveOnClose
                onToggled: settingsRoot.backend.updateSetting("saveOnClose", !settingsRoot.backend.saveOnClose)
            }

        }

        SettingsSection {
            title: I18n.trFor("dankNotes", "Editor & Preview")
            iconName: "edit_note"
            expanded: true

            SettingToggle {
                title: I18n.trFor("dankNotes", "Always start in preview mode (Vim)")
                description: I18n.trFor("dankNotes", "On — notes open in preview (enter edit mode via Insert / i); Off — remember last mode")
                checked: settingsRoot.backend.startInPreview
                onToggled: settingsRoot.backend.updateSetting("startInPreview", !settingsRoot.backend.startInPreview)
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spacingM

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    StyledText {
                        text: I18n.trFor("dankNotes", "Editor font size (px)")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 34
                        radius: Theme.cornerRadius
                        color: Theme.surfaceContainer
                        border.color: Theme.outlineVariant
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 4

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: fontMinusMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                                StyledText {
                                    anchors.centerIn: parent
                                    text: "−"
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.surfaceText
                                }

                                MouseArea {
                                    id: fontMinusMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var next = Math.max(10, settingsRoot.backend.editorFontSize - 1);
                                        settingsRoot.backend.updateSetting("editorFontSize", next);
                                        editorFontInput.text = String(next);
                                    }
                                }

                            }

                            TextInput {
                                id: editorFontInput

                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: String(settingsRoot.backend.editorFontSize)
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeSmall
                                clip: true
                                onTextEdited: {
                                    var fs = parseInt(text);
                                    if (!isNaN(fs) && fs >= 10 && fs <= 32)
                                        settingsRoot.backend.updateSetting("editorFontSize", fs);

                                }
                                onEditingFinished: {
                                    var fs = parseInt(text);
                                    if (isNaN(fs) || fs < 10)
                                        fs = 10;

                                    if (fs > 32)
                                        fs = 32;

                                    settingsRoot.backend.updateSetting("editorFontSize", fs);
                                    text = String(fs);
                                }
                            }

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: fontPlusMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                                StyledText {
                                    anchors.centerIn: parent
                                    text: "+"
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.surfaceText
                                }

                                MouseArea {
                                    id: fontPlusMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var next = Math.min(32, settingsRoot.backend.editorFontSize + 1);
                                        settingsRoot.backend.updateSetting("editorFontSize", next);
                                        editorFontInput.text = String(next);
                                    }
                                }

                            }

                        }

                    }

                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    StyledText {
                        text: I18n.trFor("dankNotes", "Preview zoom (%)")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 34
                        radius: Theme.cornerRadius
                        color: Theme.surfaceContainer
                        border.color: Theme.outlineVariant
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 4

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: zoomMinusMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                                StyledText {
                                    anchors.centerIn: parent
                                    text: "−"
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.surfaceText
                                }

                                MouseArea {
                                    id: zoomMinusMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var next = Math.max(50, settingsRoot.backend.previewZoom - 10);
                                        settingsRoot.backend.updateSetting("previewZoom", next);
                                        previewZoomInput.text = String(next);
                                    }
                                }

                            }

                            TextInput {
                                id: previewZoomInput

                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: String(settingsRoot.backend.previewZoom)
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeSmall
                                clip: true
                                onTextEdited: {
                                    var zm = parseInt(text);
                                    if (!isNaN(zm) && zm >= 50 && zm <= 250)
                                        settingsRoot.backend.updateSetting("previewZoom", zm);

                                }
                                onEditingFinished: {
                                    var zm = parseInt(text);
                                    if (isNaN(zm) || zm < 50)
                                        zm = 50;

                                    if (zm > 250)
                                        zm = 250;

                                    settingsRoot.backend.updateSetting("previewZoom", zm);
                                    text = String(zm);
                                }
                            }

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: zoomPlusMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                                StyledText {
                                    anchors.centerIn: parent
                                    text: "+"
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.surfaceText
                                }

                                MouseArea {
                                    id: zoomPlusMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var next = Math.min(250, settingsRoot.backend.previewZoom + 10);
                                        settingsRoot.backend.updateSetting("previewZoom", next);
                                        previewZoomInput.text = String(next);
                                    }
                                }

                            }

                        }

                    }

                }

            }

        }

        SettingsSection {
            title: I18n.trFor("dankNotes", "Window & Interface")
            iconName: "web_asset"
            expanded: false

            SettingToggle {
                title: I18n.trFor("dankNotes", "Show header tooltips")
                description: I18n.trFor("dankNotes", "Display action names and keyboard shortcuts on hover")
                checked: settingsRoot.backend.showTooltips
                onToggled: settingsRoot.backend.updateSetting("showTooltips", !settingsRoot.backend.showTooltips)
            }

            SettingToggle {
                title: I18n.trFor("dankNotes", "Wrap long names in file tree")
                description: I18n.trFor("dankNotes", "Off — truncate to a single line (...), On — wrap across multiple lines")
                checked: settingsRoot.backend.wrapTreeNames
                onToggled: settingsRoot.backend.updateSetting("wrapTreeNames", !settingsRoot.backend.wrapTreeNames)
            }

            SettingToggle {
                title: I18n.trFor("dankNotes", "Open as a standalone compositor window")
                description: I18n.trFor("dankNotes", "On — standard XDG window (title: DankNotes), Off — LayerShell side panel")
                checked: settingsRoot.backend.windowMode
                onToggled: settingsRoot.backend.updateSetting("windowMode", !settingsRoot.backend.windowMode)
            }

            SettingToggle {
                title: I18n.trFor("dankNotes", "Open panel on the left")
                description: I18n.trFor("dankNotes", "Off — slides out from the right, On — from the left")
                checked: settingsRoot.backend.panelSide === "left"
                dimmed: settingsRoot.backend.windowMode
                onToggled: settingsRoot.backend.updateSetting("openOnLeft", settingsRoot.backend.panelSide !== "left")
            }

            SettingToggle {
                title: I18n.trFor("dankNotes", "Shift active window (in panel mode)")
                description: I18n.trFor("dankNotes", "On — shifts windows left/right (ExclusionMode.Auto), Off — opens over windows")
                checked: settingsRoot.backend.shiftFocusedWindow
                dimmed: settingsRoot.backend.windowMode
                onToggled: settingsRoot.backend.updateSetting("shiftFocusedWindow", !settingsRoot.backend.shiftFocusedWindow)
            }

            SettingToggle {
                title: I18n.trFor("dankNotes", "Close on focus lost (in panel mode)")
                description: I18n.trFor("dankNotes", "Automatically hide the side panel when switching to another window (inactive in window mode)")
                checked: settingsRoot.backend.closeOnFocusLost
                dimmed: settingsRoot.backend.windowMode
                onToggled: settingsRoot.backend.updateSetting("closeOnFocusLost", !settingsRoot.backend.closeOnFocusLost)
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spacingM

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    StyledText {
                        text: I18n.trFor("dankNotes", "Panel width (px)")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 34
                        radius: Theme.cornerRadius
                        color: Theme.surfaceContainer
                        border.color: Theme.outlineVariant
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 4

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: panelMinusMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                                StyledText {
                                    anchors.centerIn: parent
                                    text: "−"
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.surfaceText
                                }

                                MouseArea {
                                    id: panelMinusMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var next = Math.max(460, settingsRoot.backend.panelWidth - 20);
                                        settingsRoot.backend.updateSetting("panelWidth", next);
                                        panelWidthInput.text = String(next);
                                    }
                                }

                            }

                            TextInput {
                                id: panelWidthInput

                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: String(settingsRoot.backend.panelWidth)
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeSmall
                                clip: true
                                onTextEdited: {
                                    var w = parseInt(text);
                                    if (!isNaN(w) && w >= 460 && w <= 1600)
                                        settingsRoot.backend.updateSetting("panelWidth", w);

                                }
                                onEditingFinished: {
                                    var w = parseInt(text);
                                    if (isNaN(w) || w < 460)
                                        w = 460;

                                    if (w > 1600)
                                        w = 1600;

                                    settingsRoot.backend.updateSetting("panelWidth", w);
                                    text = String(w);
                                }
                            }

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: panelPlusMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                                StyledText {
                                    anchors.centerIn: parent
                                    text: "+"
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.surfaceText
                                }

                                MouseArea {
                                    id: panelPlusMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var next = Math.min(1600, settingsRoot.backend.panelWidth + 20);
                                        settingsRoot.backend.updateSetting("panelWidth", next);
                                        panelWidthInput.text = String(next);
                                    }
                                }

                            }

                        }

                    }

                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    StyledText {
                        text: I18n.trFor("dankNotes", "File tree width (px)")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 34
                        radius: Theme.cornerRadius
                        color: Theme.surfaceContainer
                        border.color: Theme.outlineVariant
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 4

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: sideMinusMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                                StyledText {
                                    anchors.centerIn: parent
                                    text: "−"
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.surfaceText
                                }

                                MouseArea {
                                    id: sideMinusMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var next = Math.max(60, settingsRoot.backend.sidebarWidth - 10);
                                        settingsRoot.backend.updateSetting("sidebarWidth", next);
                                        sidebarWidthInput.text = String(next);
                                    }
                                }

                            }

                            TextInput {
                                id: sidebarWidthInput

                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: String(settingsRoot.backend.sidebarWidth)
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeSmall
                                clip: true
                                onTextEdited: {
                                    var sw = parseInt(text);
                                    if (!isNaN(sw) && sw >= 60 && sw <= 450)
                                        settingsRoot.backend.updateSetting("sidebarWidth", sw);

                                }
                                onEditingFinished: {
                                    var sw = parseInt(text);
                                    if (isNaN(sw) || sw < 60)
                                        sw = 60;

                                    if (sw > 450)
                                        sw = 450;

                                    settingsRoot.backend.updateSetting("sidebarWidth", sw);
                                    text = String(sw);
                                }
                            }

                            Rectangle {
                                width: 24
                                height: 24
                                radius: 6
                                color: sidePlusMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                                StyledText {
                                    anchors.centerIn: parent
                                    text: "+"
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.surfaceText
                                }

                                MouseArea {
                                    id: sidePlusMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        var next = Math.min(450, settingsRoot.backend.sidebarWidth + 10);
                                        settingsRoot.backend.updateSetting("sidebarWidth", next);
                                        sidebarWidthInput.text = String(next);
                                    }
                                }

                            }

                        }

                    }

                }

            }

        }

        SettingsSection {
            title: I18n.trFor("dankNotes", "Custom commands (Name | command)")
            iconName: "terminal"
            expanded: false

            StyledText {
                Layout.fillWidth: true
                text: I18n.trFor("dankNotes", "Available variables: $VAULT (folder), $FILE (full path), $REL_PATH")
                font.pixelSize: Theme.fontSizeSmall - 1
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
            }

            Rectangle {
                Layout.fillWidth: true
                height: 110
                radius: Theme.cornerRadius
                color: Theme.surfaceContainer
                border.color: Theme.outlineVariant
                border.width: 1

                Flickable {
                    anchors.fill: parent
                    anchors.margins: Theme.spacingS
                    clip: true
                    contentWidth: width
                    contentHeight: Math.max(height, customScriptsEdit.implicitHeight)

                    TextEdit {
                        id: customScriptsEdit

                        width: parent.width
                        text: settingsRoot.backend.rawCustomScripts
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeSmall - 1
                        font.family: "monospace"
                        wrapMode: TextEdit.NoWrap
                        selectByMouse: true
                        onTextChanged: settingsRoot.backend.updateSetting("customScripts", text)
                    }

                }

            }

        }

        SettingsSection {
            title: I18n.trFor("dankNotes", "Keyboard shortcuts")
            iconName: "keyboard"
            expanded: false

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [{
                        "cat": I18n.trFor("dankNotes", "Navigation and focus"),
                        "caps": ["Ctrl", "→"],
                        "desc": I18n.trFor("dankNotes", "Focus text (preview or edit)")
                    }, {
                        "cat": "",
                        "caps": ["Ctrl", "←"],
                        "desc": I18n.trFor("dankNotes", "Return focus to file tree")
                    }, {
                        "cat": "",
                        "caps": ["Ctrl", "Tab"],
                        "desc": I18n.trFor("dankNotes", "Hide or show sidebar (also Alt+B)")
                    }, {
                        "cat": "",
                        "caps": ["Esc"],
                        "desc": I18n.trFor("dankNotes", "To file tree / close popups")
                    }, {
                        "cat": "",
                        "caps": ["Alt", "←"],
                        "desc": I18n.trFor("dankNotes", "Back in opened notes history")
                    }, {
                        "cat": I18n.trFor("dankNotes", "Preview and Vim"),
                        "caps": ["Insert"],
                        "desc": I18n.trFor("dankNotes", "Preview ↔ Edit (also Ctrl+E)")
                    }, {
                        "cat": "",
                        "caps": ["i"],
                        "desc": I18n.trFor("dankNotes", "Enter edit mode (from preview)")
                    }, {
                        "cat": "",
                        "caps": ["↑ / ↓"],
                        "desc": I18n.trFor("dankNotes", "Browse notes in tree (also j / k)")
                    }, {
                        "cat": "",
                        "caps": ["Ctrl", "↑ / ↓"],
                        "desc": I18n.trFor("dankNotes", "Smooth scroll text in preview")
                    }, {
                        "cat": I18n.trFor("dankNotes", "Files and folders"),
                        "caps": ["Ctrl", "N"],
                        "desc": I18n.trFor("dankNotes", "New note or folder (end with /)")
                    }, {
                        "cat": "",
                        "caps": ["Alt", "↑"],
                        "desc": I18n.trFor("dankNotes", "Jump to pinned notes (in tree)")
                    }, {
                        "cat": "",
                        "caps": ["Alt", "P"],
                        "desc": I18n.trFor("dankNotes", "Pin or unpin note")
                    }, {
                        "cat": "",
                        "caps": ["Ctrl", "⇧", "N"],
                        "desc": I18n.trFor("dankNotes", "Quick note from template")
                    }, {
                        "cat": "",
                        "caps": ["Ctrl", "B"],
                        "desc": I18n.trFor("dankNotes", "Search file names and contents")
                    }, {
                        "cat": "",
                        "caps": ["Ctrl", "F"],
                        "desc": I18n.trFor("dankNotes", "Find text inside current note")
                    }, {
                        "cat": "",
                        "caps": ["F2"],
                        "desc": I18n.trFor("dankNotes", "Rename note or folder")
                    }, {
                        "cat": "",
                        "caps": ["Ctrl", "⇧", "M"],
                        "desc": I18n.trFor("dankNotes", "Move note or folder")
                    }, {
                        "cat": "",
                        "caps": ["Ctrl", "⇧", "Del"],
                        "desc": I18n.trFor("dankNotes", "Delete current note (confirm with Enter)")
                    }, {
                        "cat": I18n.trFor("dankNotes", "Editor and window"),
                        "caps": ["Ctrl", "S"],
                        "desc": I18n.trFor("dankNotes", "Force save note")
                    }, {
                        "cat": "",
                        "caps": ["Ctrl", "M"],
                        "desc": I18n.trFor("dankNotes", "Expand window to 80% of screen / restore size")
                    }, {
                        "cat": "",
                        "caps": ["Ctrl", "+ / − / 0"],
                        "desc": I18n.trFor("dankNotes", "Editor font or preview zoom (0 — reset)")
                    }, {
                        "cat": "",
                        "caps": ["[["],
                        "desc": I18n.trFor("dankNotes", "Link autocomplete (in Neorg also {:)")
                    }, {
                        "cat": "",
                        "caps": ["Ctrl", I18n.trFor("dankNotes", "Click")],
                        "desc": I18n.trFor("dankNotes", "Insert link to file from tree into text")
                    }, {
                        "cat": "",
                        "caps": ["Alt", I18n.trFor("dankNotes", "Click")],
                        "desc": I18n.trFor("dankNotes", "Follow [[link]] or URL in preview")
                    }, {
                        "cat": "",
                        "caps": ["Alt", "V"],
                        "desc": I18n.trFor("dankNotes", "Switch to next vault")
                    }]

                    ColumnLayout {
                        required property var modelData
                        required property int index

                        Layout.fillWidth: true
                        spacing: 4

                        StyledText {
                            visible: modelData.cat !== ""
                            Layout.topMargin: index === 0 ? 0 : Theme.spacingS
                            text: modelData.cat
                            font.pixelSize: Theme.fontSizeSmall - 2
                            font.weight: Font.DemiBold
                            color: Theme.primary
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.spacingS

                            Item {
                                Layout.preferredWidth: 118
                                height: 22

                                Row {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 3

                                    Repeater {
                                        model: modelData.caps

                                        Rectangle {
                                            required property string modelData

                                            height: 22
                                            width: Math.max(22, keyCapTxt.implicitWidth + 10)
                                            radius: 4
                                            color: Theme.surfaceContainerHighest
                                            border.color: Theme.outlineVariant
                                            border.width: 1

                                            StyledText {
                                                id: keyCapTxt

                                                anchors.centerIn: parent
                                                text: modelData
                                                font.pixelSize: Theme.fontSizeSmall - 2
                                                font.family: "monospace"
                                                font.weight: Font.Medium
                                                color: Theme.surfaceText
                                            }

                                        }

                                    }

                                }

                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: modelData.desc
                                font.pixelSize: Theme.fontSizeSmall - 1
                                color: Theme.surfaceVariantText
                                wrapMode: Text.WordWrap
                            }

                        }

                    }

                }

            }

        }

        Rectangle {
            Layout.alignment: Qt.AlignRight
            Layout.topMargin: Theme.spacingXS
            width: 120
            height: 34
            radius: Theme.cornerRadius
            color: backBtnMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.primary

            StyledText {
                anchors.centerIn: parent
                text: I18n.trFor("dankNotes", "Done")
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.onPrimary
            }

            MouseArea {
                id: backBtnMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    settingsRoot.backend.updateSetting("customScripts", customScriptsEdit.text);
                    var w = parseInt(panelWidthInput.text);
                    if (!isNaN(w) && w >= 460 && w <= 1600)
                        settingsRoot.backend.updateSetting("panelWidth", w);

                    var sw = parseInt(sidebarWidthInput.text);
                    if (!isNaN(sw) && sw >= 60 && sw <= 450)
                        settingsRoot.backend.updateSetting("sidebarWidth", sw);

                    var fs = parseInt(editorFontInput.text);
                    if (!isNaN(fs) && fs >= 10 && fs <= 32)
                        settingsRoot.backend.updateSetting("editorFontSize", fs);

                    var zm = parseInt(previewZoomInput.text);
                    if (!isNaN(zm) && zm >= 50 && zm <= 250)
                        settingsRoot.backend.updateSetting("previewZoom", zm);

                    settingsRoot.closeRequested();
                }
            }

        }

    }

    component SettingsSection: Rectangle {
        id: sectionBox

        property string title: ""
        property string iconName: ""
        property bool expanded: false
        default property alias content: sectionBody.data

        Layout.fillWidth: true
        implicitHeight: sectionCol.implicitHeight + Theme.spacingM * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh
        border.color: Theme.outlineVariant
        border.width: 1

        ColumnLayout {
            id: sectionCol

            anchors.fill: parent
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingM

            Item {
                Layout.fillWidth: true
                implicitHeight: headerRow.implicitHeight

                RowLayout {
                    id: headerRow

                    anchors.fill: parent
                    spacing: Theme.spacingS

                    DIcon {
                        visible: sectionBox.iconName !== ""
                        name: sectionBox.iconName
                        size: 16
                        color: Theme.primary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: sectionBox.title
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.DemiBold
                        color: Theme.surfaceText
                    }

                    DIcon {
                        name: sectionBox.expanded ? "expand_less" : "expand_more"
                        size: 16
                        color: Theme.surfaceVariantText
                    }

                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sectionBox.expanded = !sectionBox.expanded
                }

            }

            ColumnLayout {
                id: sectionBody

                visible: sectionBox.expanded
                Layout.fillWidth: true
                spacing: Theme.spacingM
            }

        }

    }

    component SettingToggle: RowLayout {
        id: toggleRow

        property string title: ""
        property string description: ""
        property bool checked: false
        property bool dimmed: false

        signal toggled()

        Layout.fillWidth: true
        spacing: Theme.spacingM
        opacity: dimmed ? 0.5 : 1

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            StyledText {
                text: toggleRow.title
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            StyledText {
                Layout.fillWidth: true
                text: toggleRow.description
                font.pixelSize: Theme.fontSizeSmall - 1
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
            }

        }

        Rectangle {
            width: 46
            height: 26
            radius: 13
            color: toggleRow.checked ? Theme.primary : Theme.surfaceContainerHighest
            border.color: Theme.outlineVariant
            border.width: 1

            Rectangle {
                width: 20
                height: 20
                radius: 10
                anchors.verticalCenter: parent.verticalCenter
                x: toggleRow.checked ? parent.width - width - 3 : 3
                color: toggleRow.checked ? Theme.onPrimary : Theme.surfaceText
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: toggleRow.toggled()
            }

        }

    }

}

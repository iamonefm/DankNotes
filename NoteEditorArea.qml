import "MarkdownParser.js" as MdParser
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets

Item {
    id: editorRoot

    required property var backend
    property bool previewMode: false
    property bool linkPopupVisible: false
    property int linkTriggerStart: -1
    property string linkQuery: ""
    property bool isNorgTrigger: false
    property bool scrollFlashActive: false
    property var lineOffsets: new Array()
    readonly property var linkSuggestions: {
        if (!linkPopupVisible || !Array.isArray(backend.treeModel))
            return new Array();

        var q = linkQuery.trim().toLowerCase();
        var res = new Array();
        for (var i = 0; i < backend.treeModel.length; i++) {
            var item = backend.treeModel[i];
            if (item.isDir)
                continue;

            var clean = backend.stripNoteExt(item.relPath);
            if (q === "" || item.name.toLowerCase().indexOf(q) !== -1 || clean.toLowerCase().indexOf(q) !== -1) {
                res.push({
                    "name": item.name,
                    "relPath": item.relPath,
                    "cleanPath": clean
                });
                if (res.length >= 8)
                    break;

            }
        }
        return res;
    }

    signal previewToggleRequested()
    signal editModeRequested()
    signal treeNextRequested()
    signal treePrevRequested()
    signal focusTreeRequested()

    function triggerScrollFlash() {
        scrollFlashActive = true;
        scrollFlashTimer.restart();
    }

    function rebuildLineOffsets() {
        var txt = editorArea.text || "";
        var offsets = new Array();
        offsets.push(0);
        for (var i = 0; i < txt.length; i++) {
            if (txt.charCodeAt(i) === 10)
                offsets.push(i + 1);

        }
        lineOffsets = offsets;
    }

    function ensureCursorVisible() {
        if (previewMode || editorFlick.height <= 0)
            return ;

        var r = editorArea.cursorRectangle;
        var margin = 24;
        var maxScroll = Math.max(0, editorFlick.contentHeight - editorFlick.height);
        if (r.y < editorFlick.contentY + margin)
            editorFlick.contentY = Math.max(0, r.y - margin);
        else if (r.y + r.height > editorFlick.contentY + editorFlick.height - margin)
            editorFlick.contentY = Math.min(maxScroll, r.y + r.height - editorFlick.height + margin);
    }

    function scrollPreviewBy(deltaY) {
        var maxScroll = Math.max(0, previewFlick.contentHeight - previewFlick.height);
        previewFlick.contentY = Math.max(0, Math.min(maxScroll, previewFlick.contentY + deltaY));
    }

    function focusActiveArea(moveToEnd) {
        if (previewMode) {
            previewText.forceActiveFocus();
        } else {
            editorArea.forceActiveFocus();
            if (moveToEnd)
                editorArea.cursorPosition = editorArea.text.length;

            Qt.callLater(ensureCursorVisible);
        }
        triggerScrollFlash();
    }

    function insertWikiLinkForPath(relPath) {
        if (!relPath)
            return ;

        var cleanPath = backend.stripNoteExt(relPath);
        var baseName = cleanPath.split("/").pop();
        var isCurrentNorg = backend.currentRelPath.toLowerCase().endsWith(".norg");
        var linkText = isCurrentNorg ? ("{:$" + "/" + cleanPath + ":}[" + baseName + "]") : ((cleanPath === baseName) ? ("[[" + baseName + "]]") : ("[[" + cleanPath + "|" + baseName + "]]"));
        if (previewMode)
            editModeRequested();

        Qt.callLater(function() {
            editorArea.forceActiveFocus();
            var pos = editorArea.cursorPosition;
            if (pos < 0 || pos > editorArea.text.length)
                pos = editorArea.text.length;

            editorArea.insert(pos, linkText);
            editorArea.cursorPosition = pos + linkText.length;
        });
    }

    function updateLinkAutocomplete() {
        if (previewMode) {
            linkPopupVisible = false;
            return ;
        }
        var pos = editorArea.cursorPosition;
        var textBefore = editorArea.text.slice(0, pos);
        var lastNl = textBefore.lastIndexOf("\n");
        var linePrefix = textBefore.slice(lastNl + 1);
        var wikiIdx = linePrefix.lastIndexOf("[[");
        var norgIdx = backend.enableNorg ? linePrefix.lastIndexOf("{:") : -1;
        if (wikiIdx !== -1 && wikiIdx > norgIdx) {
            var afterWiki = linePrefix.slice(wikiIdx + 2);
            if (afterWiki.indexOf("]]") === -1) {
                linkTriggerStart = lastNl + 1 + wikiIdx;
                linkQuery = afterWiki;
                isNorgTrigger = false;
                linkPopupVisible = true;
                linkPopupList.currentIndex = 0;
                return ;
            }
        } else if (norgIdx !== -1) {
            var afterNorg = linePrefix.slice(norgIdx + 2);
            if (afterNorg.indexOf("}") === -1) {
                linkTriggerStart = lastNl + 1 + norgIdx;
                linkQuery = afterNorg.replace(new RegExp("^\\$/"), "");
                isNorgTrigger = true;
                linkPopupVisible = true;
                linkPopupList.currentIndex = 0;
                return ;
            }
        }
        linkPopupVisible = false;
        linkTriggerStart = -1;
    }

    function applyLinkSuggestion(cleanPath, baseName) {
        if (linkTriggerStart < 0)
            return ;

        var pos = editorArea.cursorPosition;
        var isCurrentNorg = isNorgTrigger || backend.currentRelPath.toLowerCase().endsWith(".norg");
        var linkText = isCurrentNorg ? ("{:$" + "/" + cleanPath + ":}[" + baseName + "]") : ((cleanPath === baseName) ? ("[[" + baseName + "]]") : ("[[" + cleanPath + "|" + baseName + "]]"));
        var start = linkTriggerStart;
        linkPopupVisible = false;
        linkTriggerStart = -1;
        editorArea.remove(start, pos);
        editorArea.insert(start, linkText);
        editorArea.cursorPosition = start + linkText.length;
        editorArea.forceActiveFocus();
    }

    Timer {
        id: scrollFlashTimer

        interval: 450
        repeat: false
        onTriggered: editorRoot.scrollFlashActive = false
    }

    // Вспышка-индикатор справа при переходе фокуса в область текста (даже если скроллбар не требуется)
    Rectangle {
        z: 15
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: 4
        radius: 2
        color: Theme.primary
        opacity: editorRoot.scrollFlashActive ? 0.85 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: 220
            }

        }

    }

    // Режим предпросмотра с визуальным скроллбаром и флеш-подсветкой
    Flickable {
        id: previewFlick

        visible: editorRoot.previewMode
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: previewText.implicitHeight + 24

        TextEdit {
            id: previewText

            width: Math.max(120, previewFlick.width - 10)
            height: Math.max(previewFlick.height, implicitHeight)
            readOnly: true
            selectByMouse: true
            textFormat: TextEdit.RichText
            wrapMode: TextEdit.WordWrap
            color: Theme.surfaceText
            font.pixelSize: Theme.fontSizeMedium
            text: MdParser.renderMarkdownHtml(editorRoot.backend.currentContent, editorRoot.backend.enableNorg)
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Left && (event.modifiers & Qt.ControlModifier)) {
                    editorRoot.focusTreeRequested();
                    event.accepted = true;
                }
                if (event.key === Qt.Key_Insert || (event.key === Qt.Key_I && event.modifiers === Qt.NoModifier)) {
                    editorRoot.previewToggleRequested();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Down || (event.key === Qt.Key_J && event.modifiers === Qt.NoModifier)) {
                    if (event.modifiers & Qt.ControlModifier)
                        editorRoot.scrollPreviewBy(60);
                    else
                        editorRoot.treeNextRequested();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Up || (event.key === Qt.Key_K && event.modifiers === Qt.NoModifier)) {
                    if (event.modifiers & Qt.ControlModifier)
                        editorRoot.scrollPreviewBy(-60);
                    else
                        editorRoot.treePrevRequested();
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageDown || (event.key === Qt.Key_Space && event.modifiers === Qt.NoModifier) || (event.key === Qt.Key_D && (event.modifiers & Qt.ControlModifier))) {
                    editorRoot.scrollPreviewBy(Math.max(120, previewFlick.height * 0.8));
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageUp || (event.key === Qt.Key_Space && (event.modifiers & Qt.ShiftModifier)) || (event.key === Qt.Key_U && (event.modifiers & Qt.ControlModifier))) {
                    editorRoot.scrollPreviewBy(-Math.max(120, previewFlick.height * 0.8));
                    event.accepted = true;
                } else if (event.key === Qt.Key_Home) {
                    previewFlick.contentY = 0;
                    event.accepted = true;
                } else if (event.key === Qt.Key_End) {
                    previewFlick.contentY = Math.max(0, previewFlick.contentHeight - previewFlick.height);
                    event.accepted = true;
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.BackButton
                hoverEnabled: true
                cursorShape: previewText.linkAt(mouseX, mouseY) ? Qt.PointingHandCursor : Qt.IBeamCursor
                onPressed: function(mouse) {
                    if (mouse.button === Qt.BackButton) {
                        editorRoot.backend.goBack();
                        mouse.accepted = true;
                        return ;
                    }
                    if (mouse.modifiers & Qt.AltModifier) {
                        var link = previewText.linkAt(mouse.x, mouse.y);
                        if (link) {
                            if (link.startsWith("wiki://")) {
                                var target = decodeURIComponent(link.slice(7));
                                editorRoot.backend.openOrCreateWiki(target, false);
                            } else {
                                Qt.openUrlExternally(link);
                            }
                            mouse.accepted = true;
                            return ;
                        }
                    }
                    mouse.accepted = false;
                }
            }

        }

        ScrollBar.vertical: ScrollBar {
            id: previewScrollBar

            width: 6
            policy: (previewFlick.contentHeight > previewFlick.height + 4 || editorRoot.scrollFlashActive) ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff

            contentItem: Rectangle {
                implicitWidth: 6
                radius: 3
                color: (editorRoot.scrollFlashActive || previewScrollBar.pressed) ? Theme.primary : (previewScrollBar.hovered ? Theme.surfaceText : Theme.outlineVariant)
                opacity: (editorRoot.scrollFlashActive || previewScrollBar.pressed || previewScrollBar.hovered) ? 0.95 : 0.65

                Behavior on color {
                    ColorAnimation {
                        duration: 200
                    }

                }

            }

            background: Rectangle {
                implicitWidth: 6
                radius: 3
                color: editorRoot.scrollFlashActive ? Theme.primary : Theme.surfaceContainerHigh
                opacity: editorRoot.scrollFlashActive ? 0.25 : 0.35
            }

        }

    }

    // Режим редактора с визуальным скроллбаром и флеш-подсветкой
    Flickable {
        id: editorFlick

        visible: !editorRoot.previewMode
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: Math.max(height, editorArea.contentHeight + 28)

        Item {
            id: gutterCol

            width: 28
            height: editorArea.height

            Repeater {
                model: editorRoot.lineOffsets

                Text {
                    required property int modelData
                    required property int index

                    width: 28
                    horizontalAlignment: Text.AlignRight
                    text: String(index + 1)
                    font: editorArea.font
                    color: Theme.surfaceVariantText
                    y: {
                        var w = editorArea.width;
                        var h = editorArea.contentHeight;
                        return (w > 0 && h >= 0) ? editorArea.positionToRectangle(modelData).y : 0;
                    }
                }

            }

        }

        TextEdit {
            id: editorArea

            x: 38
            width: Math.max(120, editorFlick.width - 50)
            height: Math.max(editorFlick.height - 10, implicitHeight)
            text: editorRoot.backend.currentContent
            textFormat: TextEdit.PlainText
            color: Theme.surfaceText
            font.pixelSize: Theme.fontSizeSmall + 1
            font.family: "monospace"
            wrapMode: TextEdit.WordWrap
            selectByMouse: true
            Component.onCompleted: editorRoot.rebuildLineOffsets()
            onTextChanged: {
                editorRoot.rebuildLineOffsets();
                editorRoot.backend.markDirty(text);
                editorRoot.updateLinkAutocomplete();
                Qt.callLater(editorRoot.ensureCursorVisible);
            }
            onCursorPositionChanged: {
                editorRoot.updateLinkAutocomplete();
                editorRoot.ensureCursorVisible();
            }
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Left && (event.modifiers & Qt.ControlModifier)) {
                    editorRoot.linkPopupVisible = false;
                    editorRoot.focusTreeRequested();
                    event.accepted = true;
                    return ;
                }
                if (event.key === Qt.Key_Insert) {
                    editorRoot.linkPopupVisible = false;
                    editorRoot.previewToggleRequested();
                    event.accepted = true;
                    return ;
                }
                if (event.key === Qt.Key_PageDown) {
                    var rDown = editorArea.cursorRectangle;
                    var stepDown = Math.max(80, editorFlick.height - 40);
                    var targetYDown = Math.min(editorArea.contentHeight - 2, rDown.y + stepDown);
                    editorArea.cursorPosition = editorArea.positionAt(rDown.x, targetYDown);
                    editorRoot.ensureCursorVisible();
                    event.accepted = true;
                    return ;
                }
                if (event.key === Qt.Key_PageUp) {
                    var rUp = editorArea.cursorRectangle;
                    var stepUp = Math.max(80, editorFlick.height - 40);
                    var targetYUp = Math.max(0, rUp.y - stepUp);
                    editorArea.cursorPosition = editorArea.positionAt(rUp.x, targetYUp);
                    editorRoot.ensureCursorVisible();
                    event.accepted = true;
                    return ;
                }
                if (editorRoot.linkPopupVisible && editorRoot.linkSuggestions.length > 0) {
                    if (event.key === Qt.Key_Down) {
                        linkPopupList.currentIndex = (linkPopupList.currentIndex + 1) % editorRoot.linkSuggestions.length;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Up) {
                        linkPopupList.currentIndex = (linkPopupList.currentIndex - 1 + editorRoot.linkSuggestions.length) % editorRoot.linkSuggestions.length;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Tab) {
                        var chosen = editorRoot.linkSuggestions[linkPopupList.currentIndex];
                        if (chosen)
                            editorRoot.applyLinkSuggestion(chosen.cleanPath, chosen.name);

                        event.accepted = true;
                    } else if (event.key === Qt.Key_Escape) {
                        editorRoot.linkPopupVisible = false;
                        event.accepted = true;
                    }
                }
            }
        }

        ScrollBar.vertical: ScrollBar {
            id: editorScrollBar

            width: 6
            policy: (editorFlick.contentHeight > editorFlick.height + 4 || editorRoot.scrollFlashActive) ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff

            contentItem: Rectangle {
                implicitWidth: 6
                radius: 3
                color: (editorRoot.scrollFlashActive || editorScrollBar.pressed) ? Theme.primary : (editorScrollBar.hovered ? Theme.surfaceText : Theme.outlineVariant)
                opacity: (editorRoot.scrollFlashActive || editorScrollBar.pressed || editorScrollBar.hovered) ? 0.95 : 0.65

                Behavior on color {
                    ColorAnimation {
                        duration: 200
                    }

                }

            }

            background: Rectangle {
                implicitWidth: 6
                radius: 3
                color: editorRoot.scrollFlashActive ? Theme.primary : Theme.surfaceContainerHigh
                opacity: editorRoot.scrollFlashActive ? 0.25 : 0.35
            }

        }

    }

    // Всплывающее меню автодополнения ссылок [[...]]
    Rectangle {
        id: linkPopup

        visible: !editorRoot.previewMode && editorRoot.linkPopupVisible && editorRoot.linkSuggestions.length > 0
        z: 20
        width: Math.min(340, parent.width - 24)
        height: Math.min(220, linkPopupList.contentHeight + 8)
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHighest
        border.color: Theme.primary
        border.width: 1
        x: Math.max(8, Math.min(editorArea.cursorRectangle.x + 40 - editorFlick.contentX, parent.width - width - 8))
        y: {
            var belowY = editorArea.cursorRectangle.y + editorArea.cursorRectangle.height + 6 - editorFlick.contentY;
            if (belowY + height > parent.height - 8)
                return Math.max(8, editorArea.cursorRectangle.y - height - 6 - editorFlick.contentY);

            return Math.max(8, belowY);
        }

        ListView {
            id: linkPopupList

            anchors.fill: parent
            anchors.margins: 4
            clip: true
            spacing: 2
            model: editorRoot.linkSuggestions

            delegate: Rectangle {
                required property var modelData
                required property int index

                width: ListView.view.width
                height: 26
                radius: Theme.cornerRadius * 0.75
                color: (linkPopupList.currentIndex === index || popItemMouse.containsMouse) ? Theme.primary : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    DIcon {
                        name: "article"
                        size: 13
                        color: linkPopupList.currentIndex === index ? Theme.onPrimary : Theme.primary
                    }

                    StyledText {
                        text: modelData.name
                        font.pixelSize: Theme.fontSizeSmall - 1
                        font.weight: Font.Medium
                        color: linkPopupList.currentIndex === index ? Theme.onPrimary : Theme.surfaceText
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: modelData.cleanPath !== modelData.name
                        text: modelData.cleanPath
                        font.pixelSize: Theme.fontSizeSmall - 2
                        color: linkPopupList.currentIndex === index ? Theme.onPrimary : Theme.surfaceVariantText
                        elide: Text.ElideMiddle
                        horizontalAlignment: Text.AlignRight
                    }

                }

                MouseArea {
                    id: popItemMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: linkPopupList.currentIndex = index
                    onClicked: editorRoot.applyLinkSuggestion(modelData.cleanPath, modelData.name)
                }

            }

        }

    }

}

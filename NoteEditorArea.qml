import "MarkdownParser.js" as MdParser
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets

Item {
    // 2. Neorg задачи: - ( ) / - (-) / - (!) / - (?) <-> - (x)
    // datetime или now

    id: editorRoot

    required property var backend
    property bool previewMode: false
    property bool linkPopupVisible: false
    property int linkTriggerStart: -1
    property string linkQuery: ""
    property bool isNorgTrigger: false
    property bool scrollFlashActive: false
    property var lineOffsets: new Array()
    // Состояние поиска внутри заметки
    property bool findBarVisible: false
    property string findQuery: ""
    property var findMatches: new Array()
    property int currentMatchIndex: -1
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
    property bool contextMenuVisible: false
    property real contextMenuX: 0
    property real contextMenuY: 0
    property bool contextFormatExpanded: false
    property string contextSelectedText: ""
    property int contextSelStart: 0
    property int contextSelEnd: 0
    property string contextHoveredLink: ""

    signal previewToggleRequested()
    signal editModeRequested()
    signal treeNextRequested()
    signal treePrevRequested()
    signal focusTreeRequested()
    signal searchInVaultRequested(string queryText)

    function adjustFontOrZoom(deltaStep) {
        if (previewMode) {
            var nextZoom = Math.max(50, Math.min(250, backend.previewZoom + deltaStep * 10));
            backend.updateSetting("previewZoom", nextZoom);
        } else {
            var nextSize = Math.max(10, Math.min(32, backend.editorFontSize + deltaStep));
            backend.updateSetting("editorFontSize", nextSize);
        }
    }

    function resetFontOrZoom() {
        if (previewMode)
            backend.updateSetting("previewZoom", 100);
        else
            backend.updateSetting("editorFontSize", 14);
    }

    function openFindBar() {
        var activeEdit = previewMode ? previewText : editorArea;
        if (activeEdit.selectedText && activeEdit.selectedText.indexOf("\n") === -1)
            findQuery = activeEdit.selectedText;

        findBarVisible = true;
        findInput.text = findQuery;
        updateFindMatches(true);
        Qt.callLater(function() {
            findInput.forceActiveFocus();
            findInput.selectAll();
        });
    }

    function closeFindBar() {
        findBarVisible = false;
        focusActiveArea(false);
    }

    function openTextContextMenu(mouseX, mouseY, isPreview, hoveredLink) {
        var activeEdit = isPreview ? previewText : editorArea;
        contextSelectedText = activeEdit.selectedText || "";
        contextSelStart = activeEdit.selectionStart;
        contextSelEnd = activeEdit.selectionEnd;
        contextHoveredLink = hoveredLink || "";
        contextFormatExpanded = false;
        var pt = activeEdit.mapToItem(editorRoot, mouseX, mouseY);
        var menuW = 236;
        var approxH = isPreview ? 180 : 280;
        contextMenuX = Math.max(8, Math.min(pt.x, editorRoot.width - menuW - 8));
        contextMenuY = Math.max(8, Math.min(pt.y, editorRoot.height - approxH - 8));
        contextMenuVisible = true;
    }

    function closeTextContextMenu() {
        contextMenuVisible = false;
        contextFormatExpanded = false;
    }

    function applyContextFormat(kind) {
        if (previewMode || contextSelEnd <= contextSelStart)
            return ;

        var raw = editorArea.text.slice(contextSelStart, contextSelEnd);
        var isNorg = backend.currentRelPath.toLowerCase().endsWith(".norg");
        var formatted = raw;
        if (kind === "bold") {
            formatted = isNorg ? ("*" + raw + "*") : ("**" + raw + "**");
        } else if (kind === "italic") {
            formatted = isNorg ? ("/" + raw + "/") : ("*" + raw + "*");
        } else if (kind === "code") {
            formatted = "`" + raw + "`";
        } else if (kind === "quote") {
            formatted = raw.split("\n").map(function(l) {
                return (isNorg ? "| " : "> ") + l;
            }).join("\n");
        } else if (kind === "task") {
            formatted = raw.split("\n").map(function(l) {
                return (isNorg ? "- ( ) " : "- [ ] ") + l;
            }).join("\n");
        } else if (kind === "wikilink") {
            var clean = raw.trim().replace(/\n+/g, " ");
            formatted = isNorg ? ("{:$" + "/" + clean + ":}[" + clean + "]") : ("[[" + clean + "]]");
        }
        editorArea.remove(contextSelStart, contextSelEnd);
        editorArea.insert(contextSelStart, formatted);
        editorArea.cursorPosition = contextSelStart + formatted.length;
        closeTextContextMenu();
        editorArea.forceActiveFocus();
    }

    function toggleCheckboxAtLine(lineIdx) {
        // 2. Neorg задачи (в списках - ( ) и в заголовках * ( )):

        var content = backend.currentContent || "";
        var lines = content.split("\n");
        if (lineIdx < 0 || lineIdx >= lines.length)
            return ;

        var line = lines[lineIdx];
        var updated = line;
        // 1. Markdown задачи: - [ ] <-> - [x]
        if (/^(\s*-\s*)\[ \](\s+.*)$/.test(line))
            updated = line.replace(/^(\s*-\s*)\[ \](\s+.*)$/, "$1[x]$2");
        else if (/^(\s*-\s*)\[[xX]\](\s+.*)$/.test(line))
            updated = line.replace(/^(\s*-\s*)\[[xX]\](\s+.*)$/, "$1[ ]$2");
        else if (/^(\s*(?:-+|\*+)\s+)\([- !?]\)(\s+.*)$/.test(line))
            updated = line.replace(/^(\s*(?:-+|\*+)\s+)\([- !?]\)(\s+.*)$/, "$1(x)$2");
        else if (/^(\s*(?:-+|\*+)\s+)\([xX]\)(\s+.*)$/.test(line))
            updated = line.replace(/^(\s*(?:-+|\*+)\s+)\([xX]\)(\s+.*)$/, "$1( )$2");
        if (updated !== line) {
            var prevY = previewFlick.contentY;
            lines[lineIdx] = updated;
            backend.markDirty(lines.join("\n"));
            Qt.callLater(function() {
                var maxY = Math.max(0, previewFlick.contentHeight - previewFlick.height);
                previewFlick.contentY = Math.min(maxY, prevY);
            });
        }
    }

    function expandDateTriggerOnSpace() {
        if (previewMode)
            return false;

        var pos = editorArea.cursorPosition;
        if (pos <= 0 || pos > editorArea.text.length)
            return false;

        var before = editorArea.text.slice(0, pos);
        var m = before.match(/(?:^|\s)((?:\*\*|@|\/)(?:date|datetime|time|now|дата|время))$/i);
        if (!m)
            return false;

        var token = m[1].toLowerCase();
        var cleanKey = token.replace(/^(?:\*\*|@|\/)/, "");
        var now = new Date();
        var replacement = "";
        if (cleanKey === "date" || cleanKey === "дата")
            replacement = Qt.formatDateTime(now, "yyyy-MM-dd");
        else if (cleanKey === "time" || cleanKey === "время")
            replacement = Qt.formatDateTime(now, "HH:mm");
        else
            replacement = Qt.formatDateTime(now, "yyyy-MM-dd HH:mm");
        var startIdx = pos - m[1].length;
        editorArea.remove(startIdx, pos);
        editorArea.insert(startIdx, replacement + " ");
        editorArea.cursorPosition = startIdx + replacement.length + 1;
        return true;
    }

    function extractSelectionToNewNote() {
        if (contextSelEnd <= contextSelStart)
            return ;

        var raw = editorArea.text.slice(contextSelStart, contextSelEnd).trim();
        if (!raw)
            return ;

        var lines = raw.split("\n");
        var rawTitle = lines[0].replace(/^[#*\-\s\[\]>|]+/, "").trim();
        if (!rawTitle)
            rawTitle = "Заметка_" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss");

        if (rawTitle.length > 50)
            rawTitle = rawTitle.slice(0, 50).trim();

        rawTitle = rawTitle.replace(/[\/\\:*?"<>|]/g, "_");
        var isNorg = backend.currentRelPath.toLowerCase().endsWith(".norg");
        var linkText = isNorg ? ("{:$" + "/" + rawTitle + ":}[" + rawTitle + "]") : ("[[" + rawTitle + "]]");
        if (!previewMode) {
            editorArea.remove(contextSelStart, contextSelEnd);
            editorArea.insert(contextSelStart, linkText);
        }
        closeTextContextMenu();
        backend.openOrCreateWiki(rawTitle, true);
        if (lines.length > 1) {
            var body = lines.slice(1).join("\n").trim();
            if (body)
                Qt.callLater(function() {
                backend.markDirty(backend.currentContent + "\n" + body + "\n");
            });

        }
    }

    function jumpToCurrentMatch() {
        var targetPos = -1;
        if (currentMatchIndex >= 0 && currentMatchIndex < findMatches.length)
            targetPos = findMatches[currentMatchIndex].start;

        findBarVisible = false;
        if (previewMode)
            editModeRequested();

        Qt.callLater(function() {
            editorArea.forceActiveFocus();
            if (targetPos >= 0 && targetPos <= editorArea.text.length)
                editorArea.cursorPosition = targetPos;

            ensureCursorVisible();
            triggerScrollFlash();
        });
    }

    function updateFindMatches(jumpToNearest) {
        var q = findQuery.toLowerCase();
        if (!q) {
            findMatches = new Array();
            currentMatchIndex = -1;
            return ;
        }
        var activeEdit = previewMode ? previewText : editorArea;
        var plain = activeEdit.getText(0, activeEdit.length).toLowerCase();
        var matches = new Array();
        var pos = 0;
        while (true) {
            var idx = plain.indexOf(q, pos);
            if (idx === -1)
                break;

            matches.push({
                "start": idx,
                "end": idx + q.length
            });
            pos = idx + Math.max(1, q.length);
        }
        findMatches = matches;
        if (matches.length === 0) {
            currentMatchIndex = -1;
            return ;
        }
        if (jumpToNearest) {
            var curPos = activeEdit.cursorPosition;
            var foundIdx = 0;
            for (var i = 0; i < matches.length; i++) {
                if (matches[i].start >= curPos) {
                    foundIdx = i;
                    break;
                }
            }
            currentMatchIndex = foundIdx;
        } else if (currentMatchIndex >= matches.length || currentMatchIndex < 0) {
            currentMatchIndex = 0;
        }
        highlightCurrentMatch();
    }

    function highlightCurrentMatch() {
        if (currentMatchIndex < 0 || currentMatchIndex >= findMatches.length)
            return ;

        var m = findMatches[currentMatchIndex];
        if (previewMode) {
            previewText.select(m.start, m.end);
            var rPrev = previewText.positionToRectangle(m.start);
            var maxPrevScroll = Math.max(0, previewFlick.contentHeight - previewFlick.height);
            previewFlick.contentY = Math.max(0, Math.min(maxPrevScroll, rPrev.y - previewFlick.height * 0.35));
        } else {
            editorArea.select(m.start, m.end);
            var rEd = editorArea.positionToRectangle(m.start);
            var maxEdScroll = Math.max(0, editorFlick.contentHeight - editorFlick.height);
            editorFlick.contentY = Math.max(0, Math.min(maxEdScroll, rEd.y - editorFlick.height * 0.35));
        }
    }

    function findNext() {
        if (findMatches.length === 0) {
            updateFindMatches(true);
            return ;
        }
        currentMatchIndex = (currentMatchIndex + 1) % findMatches.length;
        highlightCurrentMatch();
    }

    function findPrev() {
        if (findMatches.length === 0) {
            updateFindMatches(true);
            return ;
        }
        currentMatchIndex = (currentMatchIndex - 1 + findMatches.length) % findMatches.length;
        highlightCurrentMatch();
    }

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
        if (previewMode || editorFlick.height <= 0 || findInput.activeFocus)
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

    onPreviewModeChanged: {
        if (findBarVisible && findQuery !== "")
            Qt.callLater(function() {
            updateFindMatches(false);
        });

    }

    Connections {
        function onCurrentRelPathChanged() {
            if (editorRoot.findBarVisible && editorRoot.findQuery !== "")
                Qt.callLater(function() {
                editorRoot.updateFindMatches(true);
            });

        }

        target: editorRoot.backend
    }

    Timer {
        id: scrollFlashTimer

        interval: 450
        repeat: false
        onTriggered: editorRoot.scrollFlashActive = false
    }
    // Панель поиска внутри заметки (Ctrl+F)

    Rectangle {
        id: findBar

        visible: editorRoot.findBarVisible
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 34
        z: 18
        radius: Theme.cornerRadius * 0.75
        color: Theme.surfaceContainerHigh
        border.color: Theme.primary
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.spacingS
            anchors.rightMargin: Theme.spacingXS
            spacing: 4

            DIcon {
                name: "search"
                size: 14
                color: Theme.primary
            }

            TextInput {
                id: findInput

                Layout.fillWidth: true
                Layout.minimumWidth: 0
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeSmall
                clip: true
                onTextChanged: {
                    if (editorRoot.findQuery !== text) {
                        editorRoot.findQuery = text;
                        editorRoot.updateFindMatches(true);
                    }
                }
                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (event.modifiers & Qt.ControlModifier)
                            editorRoot.jumpToCurrentMatch();
                        else if (event.modifiers & Qt.ShiftModifier)
                            editorRoot.findPrev();
                        else
                            editorRoot.findNext();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_F3) {
                        if (event.modifiers & Qt.ShiftModifier)
                            editorRoot.findPrev();
                        else
                            editorRoot.findNext();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Down) {
                        editorRoot.findNext();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Up) {
                        editorRoot.findPrev();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Escape) {
                        editorRoot.closeFindBar();
                        event.accepted = true;
                    }
                }

                Text {
                    anchors.fill: parent
                    text: "Найти в заметке (Enter / Shift+Enter)..."
                    color: Theme.surfaceVariantText
                    font: parent.font
                    elide: Text.ElideRight
                    visible: !findInput.text
                }

            }

            StyledText {
                visible: editorRoot.findQuery !== ""
                text: editorRoot.findMatches.length > 0 ? ((editorRoot.currentMatchIndex + 1) + " / " + editorRoot.findMatches.length) : "0 / 0"
                font.pixelSize: Theme.fontSizeSmall - 2
                font.family: "monospace"
                color: editorRoot.findMatches.length > 0 ? Theme.surfaceVariantText : Theme.error
            }

            Rectangle {
                width: 22
                height: 22
                radius: 4
                color: prevMatchMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: "keyboard_arrow_up"
                    size: 15
                    color: Theme.surfaceText
                }

                MouseArea {
                    id: prevMatchMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: editorRoot.findPrev()
                }

            }

            Rectangle {
                width: 22
                height: 22
                radius: 4
                color: nextMatchMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: "keyboard_arrow_down"
                    size: 15
                    color: Theme.surfaceText
                }

                MouseArea {
                    id: nextMatchMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: editorRoot.findNext()
                }

            }

            Rectangle {
                width: 22
                height: 22
                radius: 4
                color: closeFindMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 14
                    color: Theme.surfaceVariantText
                }

                MouseArea {
                    id: closeFindMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: editorRoot.closeFindBar()
                }

            }

        }

    }
    // Вспышка-индикатор справа при переходе фокуса в область текста

    Rectangle {
        z: 15
        anchors.top: editorRoot.findBarVisible ? findBar.bottom : parent.top
        anchors.topMargin: editorRoot.findBarVisible ? 6 : 0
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
        anchors.top: editorRoot.findBarVisible ? findBar.bottom : parent.top
        anchors.topMargin: editorRoot.findBarVisible ? 6 : 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        clip: true
        contentWidth: width
        contentHeight: previewText.implicitHeight + 24

        TextEdit {
            id: previewText

            width: Math.max(120, previewFlick.width - 10)
            height: Math.max(previewFlick.height, implicitHeight)
            readOnly: true
            selectByMouse: true
            selectionColor: Theme.primary
            selectedTextColor: Theme.onPrimary
            textFormat: TextEdit.RichText
            wrapMode: TextEdit.WordWrap
            color: Theme.surfaceText
            font.pixelSize: Math.max(9, Math.round(Theme.fontSizeMedium * (editorRoot.backend.previewZoom / 100)))
            text: MdParser.renderMarkdownHtml(editorRoot.backend.currentContent, editorRoot.backend.enableNorg)
            Keys.onPressed: function(event) {
                if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_Equal || event.key === Qt.Key_Plus)) {
                    editorRoot.adjustFontOrZoom(1);
                    event.accepted = true;
                    return ;
                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Minus) {
                    editorRoot.adjustFontOrZoom(-1);
                    event.accepted = true;
                    return ;
                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_0) {
                    editorRoot.resetFontOrZoom();
                    event.accepted = true;
                    return ;
                }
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
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.BackButton
                hoverEnabled: true
                cursorShape: previewText.linkAt(mouseX, mouseY) ? Qt.PointingHandCursor : Qt.IBeamCursor
                onPressed: function(mouse) {
                    if (mouse.button === Qt.LeftButton) {
                        var clickedLink = previewText.linkAt(mouse.x, mouse.y);
                        if (clickedLink && clickedLink.startsWith("task://")) {
                            var lineNum = parseInt(clickedLink.slice(7));
                            if (!isNaN(lineNum))
                                editorRoot.toggleCheckboxAtLine(lineNum);

                            mouse.accepted = true;
                            return ;
                        }
                    }
                    if (editorRoot.contextMenuVisible && mouse.button !== Qt.RightButton)
                        editorRoot.closeTextContextMenu();

                    if (mouse.button === Qt.BackButton) {
                        editorRoot.backend.goBack();
                        mouse.accepted = true;
                        return ;
                    }
                    if (mouse.button === Qt.RightButton) {
                        var hLink = previewText.linkAt(mouse.x, mouse.y) || "";
                        editorRoot.openTextContextMenu(mouse.x, mouse.y, true, hLink);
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
        anchors.top: editorRoot.findBarVisible ? findBar.bottom : parent.top
        anchors.topMargin: editorRoot.findBarVisible ? 6 : 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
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
            selectionColor: Theme.primary
            selectedTextColor: Theme.onPrimary
            font.pixelSize: editorRoot.backend.editorFontSize
            font.family: "monospace"
            wrapMode: TextEdit.WordWrap
            selectByMouse: true
            Component.onCompleted: editorRoot.rebuildLineOffsets()
            onTextChanged: {
                editorRoot.rebuildLineOffsets();
                editorRoot.backend.markDirty(text);
                editorRoot.updateLinkAutocomplete();
                if (editorRoot.findBarVisible && editorRoot.findQuery !== "")
                    editorRoot.updateFindMatches(false);

                Qt.callLater(editorRoot.ensureCursorVisible);
            }
            onCursorPositionChanged: {
                editorRoot.updateLinkAutocomplete();
                editorRoot.ensureCursorVisible();
            }
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Space && event.modifiers === Qt.NoModifier) {
                    if (editorRoot.expandDateTriggerOnSpace()) {
                        event.accepted = true;
                        return ;
                    }
                }
                if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_Equal || event.key === Qt.Key_Plus)) {
                    editorRoot.adjustFontOrZoom(1);
                    event.accepted = true;
                    return ;
                }
                if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Minus) {
                    editorRoot.adjustFontOrZoom(-1);
                    event.accepted = true;
                    return ;
                }
                if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_0) {
                    editorRoot.resetFontOrZoom();
                    event.accepted = true;
                    return ;
                }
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

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onPressed: function(mouse) {
                    if (mouse.button === Qt.RightButton) {
                        editorRoot.openTextContextMenu(mouse.x, mouse.y, false, "");
                        mouse.accepted = true;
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
            var belowY = editorArea.cursorRectangle.y + editorArea.cursorRectangle.height + 6 - editorFlick.contentY + (editorRoot.findBarVisible ? 40 : 0);
            if (belowY + height > parent.height - 8)
                return Math.max(8, editorArea.cursorRectangle.y - height - 6 - editorFlick.contentY + (editorRoot.findBarVisible ? 40 : 0));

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
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: modelData.name
                        font.pixelSize: Theme.fontSizeSmall - 1
                        font.weight: Font.Medium
                        color: linkPopupList.currentIndex === index ? Theme.onPrimary : Theme.surfaceText
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }

                    StyledText {
                        visible: modelData.cleanPath !== modelData.name
                        Layout.maximumWidth: 135
                        text: modelData.cleanPath
                        font.pixelSize: Theme.fontSizeSmall - 2
                        color: linkPopupList.currentIndex === index ? Theme.onPrimary : Theme.surfaceVariantText
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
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
    // Прозрачная подложка для закрытия контекстного меню при клике мимо

    MouseArea {
        anchors.fill: parent
        visible: editorRoot.contextMenuVisible
        z: 24
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: function(mouse) {
            editorRoot.closeTextContextMenu();
            mouse.accepted = true;
        }
    }

    // Контекстное меню по правому клику на тексте
    Rectangle {
        id: textContextMenu

        visible: editorRoot.contextMenuVisible
        z: 25
        x: editorRoot.contextMenuX
        y: editorRoot.contextMenuY
        width: 236
        height: ctxCol.implicitHeight + 12
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHighest
        border.color: Theme.primary
        border.width: 1

        Column {
            id: ctxCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 6
            spacing: 2

            // Открыть ссылку (если кликнули по ссылке в предпросмотре)
            Rectangle {
                visible: editorRoot.contextHoveredLink !== ""
                width: parent.width
                height: 28
                radius: Theme.cornerRadius * 0.6
                color: ctxOpenLinkMouse.containsMouse ? Theme.primary : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    DIcon {
                        name: "open_in_new"
                        size: 14
                        color: ctxOpenLinkMouse.containsMouse ? Theme.onPrimary : Theme.primary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: "Открыть ссылку"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: ctxOpenLinkMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                }

                MouseArea {
                    id: ctxOpenLinkMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var lnk = editorRoot.contextHoveredLink;
                        editorRoot.closeTextContextMenu();
                        if (lnk.startsWith("wiki://"))
                            editorRoot.backend.openOrCreateWiki(decodeURIComponent(lnk.slice(7)), false);
                        else
                            Qt.openUrlExternally(lnk);
                    }
                }

            }

            // Вырезать (только в редакторе при наличии выделения)
            Rectangle {
                visible: !editorRoot.previewMode && editorRoot.contextSelectedText !== ""
                width: parent.width
                height: 28
                radius: Theme.cornerRadius * 0.6
                color: ctxCutMouse.containsMouse ? Theme.primary : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    DIcon {
                        name: "content_cut"
                        size: 14
                        color: ctxCutMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: "Вырезать"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: ctxCutMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                    StyledText {
                        text: "Ctrl+X"
                        font.pixelSize: Theme.fontSizeSmall - 2
                        color: ctxCutMouse.containsMouse ? Theme.onPrimary : Theme.surfaceVariantText
                    }

                }

                MouseArea {
                    id: ctxCutMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        editorArea.cut();
                        editorRoot.closeTextContextMenu();
                        editorArea.forceActiveFocus();
                    }
                }

            }

            // Копировать (если есть выделение)
            Rectangle {
                visible: editorRoot.contextSelectedText !== ""
                width: parent.width
                height: 28
                radius: Theme.cornerRadius * 0.6
                color: ctxCopyMouse.containsMouse ? Theme.primary : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    DIcon {
                        name: "content_copy"
                        size: 14
                        color: ctxCopyMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: "Копировать"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: ctxCopyMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                    StyledText {
                        text: "Ctrl+C"
                        font.pixelSize: Theme.fontSizeSmall - 2
                        color: ctxCopyMouse.containsMouse ? Theme.onPrimary : Theme.surfaceVariantText
                    }

                }

                MouseArea {
                    id: ctxCopyMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (editorRoot.previewMode)
                            previewText.copy();
                        else
                            editorArea.copy();
                        editorRoot.closeTextContextMenu();
                    }
                }

            }

            // Вставить (только в редакторе)
            Rectangle {
                visible: !editorRoot.previewMode
                width: parent.width
                height: 28
                radius: Theme.cornerRadius * 0.6
                color: ctxPasteMouse.containsMouse ? Theme.primary : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    DIcon {
                        name: "content_paste"
                        size: 14
                        color: ctxPasteMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: "Вставить"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: ctxPasteMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                    StyledText {
                        text: "Ctrl+V"
                        font.pixelSize: Theme.fontSizeSmall - 2
                        color: ctxPasteMouse.containsMouse ? Theme.onPrimary : Theme.surfaceVariantText
                    }

                }

                MouseArea {
                    id: ctxPasteMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        editorArea.paste();
                        editorRoot.closeTextContextMenu();
                        editorArea.forceActiveFocus();
                    }
                }

            }

            // Вставить текущую дату и время (только в редакторе)
            Rectangle {
                visible: !editorRoot.previewMode
                width: parent.width
                height: 28
                radius: Theme.cornerRadius * 0.6
                color: ctxDateMouse.containsMouse ? Theme.primary : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    DIcon {
                        name: "event"
                        size: 14
                        color: ctxDateMouse.containsMouse ? Theme.onPrimary : Theme.primary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: "Вставить дату и время"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: ctxDateMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                }

                MouseArea {
                    id: ctxDateMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var stamp = Qt.formatDateTime(new Date(), "yyyy-MM-dd HH:mm");
                        var pos = editorArea.cursorPosition;
                        editorArea.insert(pos, stamp);
                        editorArea.cursorPosition = pos + stamp.length;
                        editorRoot.closeTextContextMenu();
                        editorArea.forceActiveFocus();
                    }
                }

            }

            // Выделить всё
            Rectangle {
                width: parent.width
                height: 28
                radius: Theme.cornerRadius * 0.6
                color: ctxSelAllMouse.containsMouse ? Theme.primary : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    DIcon {
                        name: "select_all"
                        size: 14
                        color: ctxSelAllMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: "Выделить всё"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: ctxSelAllMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                    StyledText {
                        text: "Ctrl+A"
                        font.pixelSize: Theme.fontSizeSmall - 2
                        color: ctxSelAllMouse.containsMouse ? Theme.onPrimary : Theme.surfaceVariantText
                    }

                }

                MouseArea {
                    id: ctxSelAllMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (editorRoot.previewMode) {
                            previewText.selectAll();
                            previewText.forceActiveFocus();
                        } else {
                            editorArea.selectAll();
                            editorArea.forceActiveFocus();
                        }
                        editorRoot.closeTextContextMenu();
                    }
                }

            }

            // Разделитель для действий с выделением
            Rectangle {
                visible: editorRoot.contextSelectedText !== ""
                width: parent.width
                height: 1
                color: Theme.outlineVariant
                opacity: 0.4
            }

            // Найти в текущей заметке
            Rectangle {
                visible: editorRoot.contextSelectedText !== ""
                width: parent.width
                height: 28
                radius: Theme.cornerRadius * 0.6
                color: ctxFindNoteMouse.containsMouse ? Theme.primary : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    DIcon {
                        name: "find_in_page"
                        size: 14
                        color: ctxFindNoteMouse.containsMouse ? Theme.onPrimary : Theme.primary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: "Найти в заметке"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: ctxFindNoteMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                }

                MouseArea {
                    id: ctxFindNoteMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var q = editorRoot.contextSelectedText.split("\n")[0];
                        editorRoot.closeTextContextMenu();
                        editorRoot.findQuery = q;
                        editorRoot.openFindBar();
                    }
                }

            }

            // Найти по всем заметкам в хранилище
            Rectangle {
                visible: editorRoot.contextSelectedText !== ""
                width: parent.width
                height: 28
                radius: Theme.cornerRadius * 0.6
                color: ctxFindVaultMouse.containsMouse ? Theme.primary : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    DIcon {
                        name: "search"
                        size: 14
                        color: ctxFindVaultMouse.containsMouse ? Theme.onPrimary : Theme.primary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: "Найти по хранилищу"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: ctxFindVaultMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                }

                MouseArea {
                    id: ctxFindVaultMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var q = editorRoot.contextSelectedText.split("\n")[0].trim();
                        editorRoot.closeTextContextMenu();
                        editorRoot.searchInVaultRequested(q);
                    }
                }

            }

            // Вынести выделение в новую заметку (и заменить на [[ссылку]])
            Rectangle {
                visible: editorRoot.contextSelectedText !== ""
                width: parent.width
                height: 28
                radius: Theme.cornerRadius * 0.6
                color: ctxExtractMouse.containsMouse ? Theme.primary : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    DIcon {
                        name: "note_add"
                        size: 14
                        color: ctxExtractMouse.containsMouse ? Theme.onPrimary : Theme.primary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: "Вынести в новую заметку"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: ctxExtractMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                    }

                }

                MouseArea {
                    id: ctxExtractMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: editorRoot.extractSelectionToNewNote()
                }

            }

            // КАТ: Форматирование (только в редакторе при наличии выделения)
            Rectangle {
                visible: !editorRoot.previewMode && editorRoot.contextSelectedText !== ""
                width: parent.width
                height: 28
                radius: Theme.cornerRadius * 0.6
                color: ctxFmtHeaderMouse.containsMouse ? Theme.surfaceContainerHigh : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    DIcon {
                        name: "format_bold"
                        size: 14
                        color: Theme.primary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: "Форматирование"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                    }

                    DIcon {
                        name: editorRoot.contextFormatExpanded ? "expand_less" : "expand_more"
                        size: 14
                        color: Theme.surfaceVariantText
                    }

                }

                MouseArea {
                    id: ctxFmtHeaderMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: editorRoot.contextFormatExpanded = !editorRoot.contextFormatExpanded
                }

            }

            // Содержимое ката «Форматирование»
            Column {
                visible: !editorRoot.previewMode && editorRoot.contextSelectedText !== "" && editorRoot.contextFormatExpanded
                width: parent.width
                spacing: 2

                Repeater {
                    model: [{
                        "kind": "bold",
                        "icon": "format_bold",
                        "label": "Жирный"
                    }, {
                        "kind": "italic",
                        "icon": "format_italic",
                        "label": "Курсив"
                    }, {
                        "kind": "code",
                        "icon": "code",
                        "label": "Моноширинный код"
                    }, {
                        "kind": "quote",
                        "icon": "format_quote",
                        "label": "Цитата"
                    }, {
                        "kind": "task",
                        "icon": "check_box",
                        "label": "Список задач"
                    }, {
                        "kind": "wikilink",
                        "icon": "link",
                        "label": "Оформить как [[ссылку]]"
                    }]

                    Rectangle {
                        required property var modelData

                        width: parent.width
                        height: 26
                        radius: Theme.cornerRadius * 0.6
                        color: fmtItemMouse.containsMouse ? Theme.primary : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 8
                            spacing: 8

                            DIcon {
                                name: modelData.icon
                                size: 13
                                color: fmtItemMouse.containsMouse ? Theme.onPrimary : Theme.surfaceVariantText
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.pixelSize: Theme.fontSizeSmall - 1
                                color: fmtItemMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                            }

                        }

                        MouseArea {
                            id: fmtItemMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: editorRoot.applyContextFormat(modelData.kind)
                        }

                    }

                }

            }

        }

    }

}

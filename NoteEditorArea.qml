import "MarkdownParser.js" as MdParser
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "SnippetsDefault.js" as SnippetsDefault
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
    property bool findBarVisible: false
    property string findQuery: ""
    property var findMatches: new Array()
    property int currentMatchIndex: -1
    readonly property var linkSuggestions: {
        if (!linkPopupVisible || !Array.isArray(backend.treeModel))
            return new Array();

        var q = linkQuery.trim().toLowerCase();
        var res = new Array();
        for (let i = 0; i < backend.treeModel.length; i++) {
            let item = backend.treeModel[i];
            if (item.isDir)
                continue;

            const clean = backend.stripNoteExt(item.relPath);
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
    property real contextClickY: 0
    readonly property bool isNorgDoc: backend.enableNorg && backend.currentRelPath.toLowerCase().endsWith(".norg")
    property bool snippetPopupVisible: false
    property int snippetTriggerStart: -1
    property string snippetQuery: ""
    readonly property var snippetSuggestions: {
        if (!snippetPopupVisible || previewMode)
            return new Array();

        return SnippetsDefault.matchPrefix(backend.snippets, snippetQuery, isNorgDoc);
    }

    signal previewToggleRequested()
    signal editModeRequested()
    signal treeNextRequested()
    signal treePrevRequested()
    signal focusTreeRequested()
    signal searchInVaultRequested(string queryText)

    function handleSmartEnter() {
        var pos = editorArea.cursorPosition;
        if (pos < 0 || pos > editorArea.text.length || editorArea.selectionStart !== editorArea.selectionEnd)
            return false;

        var txt = editorArea.text;
        var lineStart = txt.lastIndexOf("\n", pos - 1) + 1;
        var lineBeforeCursor = txt.slice(lineStart, pos);
        var lb = String.fromCharCode(91);
        var rb = String.fromCharCode(93);
        var taskRe = new RegExp("^(\\s*(?:[-*+]|-+)\\s+)(?:" + "\\" + lb + "[ xX]" + "\\" + rb + "|\\([- xX!?]\\))\\s+(.*)$");
        var taskMatch = lineBeforeCursor.match(taskRe);
        if (taskMatch) {
            const indentPrefix = taskMatch[1];
            const body = taskMatch[2];
            const isNorgTask = lineBeforeCursor.indexOf("(") !== -1 && lineBeforeCursor.indexOf(lb) === -1;
            if (body.trim() === "") {
                editorArea.remove(lineStart, pos);
                editorArea.insert(lineStart, "\n");
                editorArea.cursorPosition = lineStart + 1;
            } else {
                const nextTask = "\n" + indentPrefix + (isNorgTask ? "( ) " : (lb + " " + rb + " "));
                editorArea.insert(pos, nextTask);
                editorArea.cursorPosition = pos + nextTask.length;
            }
            return true;
        }
        var bulletRe = new RegExp("^(\\s*(?:[-*+]|-+)\\s+)(.*)$");
        var bulletMatch = lineBeforeCursor.match(bulletRe);
        if (bulletMatch) {
            const bPrefix = bulletMatch[1];
            const bBody = bulletMatch[2];
            if (bBody.trim() === "") {
                editorArea.remove(lineStart, pos);
                editorArea.insert(lineStart, "\n");
                editorArea.cursorPosition = lineStart + 1;
            } else {
                const nextBullet = "\n" + bPrefix;
                editorArea.insert(pos, nextBullet);
                editorArea.cursorPosition = pos + nextBullet.length;
            }
            return true;
        }
        var numRe = new RegExp("^(\\s*)(\\d+)([.)]\\s+)(.*)$");
        var numMatch = lineBeforeCursor.match(numRe);
        if (numMatch) {
            const nIndent = numMatch[1];
            const nVal = parseInt(numMatch[2], 10);
            const nDelim = numMatch[3];
            const nBody = numMatch[4];
            if (nBody.trim() === "") {
                editorArea.remove(lineStart, pos);
                editorArea.insert(lineStart, "\n");
                editorArea.cursorPosition = lineStart + 1;
            } else {
                const nextNum = "\n" + nIndent + String(nVal + 1) + nDelim;
                editorArea.insert(pos, nextNum);
                editorArea.cursorPosition = pos + nextNum.length;
            }
            return true;
        }
        return false;
    }

    function handleAutoCloseLinkBrackets(event) {
        if (editorArea.selectionStart !== editorArea.selectionEnd)
            return false;

        var pos = editorArea.cursorPosition;
        var txt = editorArea.text;
        var lb = String.fromCharCode(91);
        var rb = String.fromCharCode(93);
        if (event.text === lb && pos > 0 && txt.charAt(pos - 1) === lb) {
            if (txt.slice(pos, pos + 2) !== (rb + rb)) {
                editorArea.insert(pos, lb + rb + rb);
                editorArea.cursorPosition = pos + 1;
                return true;
            }
        }
        if (isNorgDoc && event.text === ":" && pos > 0 && txt.charAt(pos - 1) === "{") {
            if (txt.slice(pos, pos + 2) !== ":}") {
                editorArea.insert(pos, "::}");
                editorArea.cursorPosition = pos + 1;
                return true;
            }
        }
        if ((event.text === rb && txt.charAt(pos) === rb) || (event.text === "}" && txt.charAt(pos) === "}")) {
            editorArea.cursorPosition = pos + 1;
            return true;
        }
        return false;
    }

    function moveSelectedLines(direction) {
        var txt = editorArea.text;
        var selStart = editorArea.selectionStart;
        var selEnd = editorArea.selectionEnd;
        var cursor = editorArea.cursorPosition;
        var hasSelection = selStart !== selEnd;
        var effectiveEnd = (hasSelection && selEnd > selStart && txt.charAt(selEnd - 1) === "\n") ? selEnd - 1 : selEnd;
        var blockStart = txt.lastIndexOf("\n", selStart - 1) + 1;
        var blockEnd = txt.indexOf("\n", effectiveEnd);
        if (blockEnd === -1)
            blockEnd = txt.length;

        if (direction < 0) {
            if (blockStart === 0)
                return ;

            const prevLineStart = txt.lastIndexOf("\n", blockStart - 2) + 1;
            const prevLine = txt.slice(prevLineStart, blockStart - 1);
            const movingBlock = txt.slice(blockStart, blockEnd);
            const shift = -(prevLine.length + 1);
            editorArea.remove(prevLineStart, blockEnd);
            editorArea.insert(prevLineStart, movingBlock + "\n" + prevLine);
            if (hasSelection)
                editorArea.select(selStart + shift, selEnd + shift);
            else
                editorArea.cursorPosition = cursor + shift;
        } else {
            if (blockEnd >= txt.length)
                return ;

            const nextLineEnd = txt.indexOf("\n", blockEnd + 1);
            if (nextLineEnd === -1)
                nextLineEnd = txt.length;

            const nextLine = txt.slice(blockEnd + 1, nextLineEnd);
            const movingBlock = txt.slice(blockStart, blockEnd);
            const shift = nextLine.length + 1;
            editorArea.remove(blockStart, nextLineEnd);
            editorArea.insert(blockStart, nextLine + "\n" + movingBlock);
            if (hasSelection)
                editorArea.select(selStart + shift, selEnd + shift);
            else
                editorArea.cursorPosition = cursor + shift;
        }
    }

    function adjustFontOrZoom(deltaStep) {
        if (previewMode) {
            const nextZoom = Math.max(50, Math.min(250, backend.previewZoom + deltaStep * 10));
            backend.updateSetting("previewZoom", nextZoom);
        } else {
            const nextSize = Math.max(10, Math.min(32, backend.editorFontSize + deltaStep));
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
        var menuW = 248;
        contextMenuX = Math.max(Theme.spacingS, Math.min(pt.x, editorRoot.width - menuW - Theme.spacingS));
        contextClickY = pt.y;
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
        var st = String.fromCharCode(42);
        var bt = String.fromCharCode(96);
        var lb = String.fromCharCode(91);
        var rb = String.fromCharCode(93);
        if (kind === "bold") {
            formatted = isNorg ? (st + raw + st) : (st + st + raw + st + st);
        } else if (kind === "italic") {
            formatted = isNorg ? ("/" + raw + "/") : (st + raw + st);
        } else if (kind === "code") {
            formatted = bt + raw + bt;
        } else if (kind === "quote") {
            formatted = raw.split("\n").map(function(l) {
                return (isNorg ? "| " : "> ") + l;
            }).join("\n");
        } else if (kind === "task") {
            formatted = raw.split("\n").map(function(l) {
                return (isNorg ? "- ( ) " : ("- " + lb + " " + rb + " ")) + l;
            }).join("\n");
        } else if (kind === "wikilink") {
            const clean = raw.trim().replace(new RegExp("\n+", "g"), " ");
            formatted = isNorg ? ("{:$" + "/" + clean + ":}" + lb + clean + rb) : (lb + lb + clean + rb + rb);
        }
        editorArea.remove(contextSelStart, contextSelEnd);
        editorArea.insert(contextSelStart, formatted);
        editorArea.cursorPosition = contextSelStart + formatted.length;
        closeTextContextMenu();
        editorArea.forceActiveFocus();
    }

    function toggleCheckboxAtLine(lineIdx) {
        var content = backend.currentContent || "";
        var lines = content.split("\n");
        if (lineIdx < 0 || lineIdx >= lines.length)
            return ;

        var line = lines[lineIdx];
        var updated = line;
        var mdUnchecked = /^(\s*[-*+]\s*)\[\s*\](.*)$/;
        var mdChecked = /^(\s*[-*+]\s*)\[[xX]\](.*)$/;
        var norgUnchecked = /^(\s*(?:-+|\*+)\s*)\([- !?]\)(.*)$/;
        var norgChecked = /^(\s*(?:-+|\*+)\s*)\([xX]\)(.*)$/;
        if (mdUnchecked.test(line))
            updated = line.replace(mdUnchecked, "$1[x]$2");
        else if (mdChecked.test(line))
            updated = line.replace(mdChecked, "$1[ ]$2");
        else if (norgUnchecked.test(line))
            updated = line.replace(norgUnchecked, "$1(x)$2");
        else if (norgChecked.test(line))
            updated = line.replace(norgChecked, "$1( )$2");
        if (updated !== line) {
            const prevY = previewFlick.contentY;
            lines[lineIdx] = updated;
            backend.markDirty(lines.join("\n"));
            Qt.callLater(function() {
                var maxY = Math.max(0, previewFlick.contentHeight - previewFlick.height);
                previewFlick.contentY = Math.min(maxY, prevY);
            });
        }
    }

    function updateSnippetAutocomplete() {
        if (previewMode || editorArea.selectionStart !== editorArea.selectionEnd) {
            snippetPopupVisible = false;
            snippetTriggerStart = -1;
            return ;
        }
        var pos = editorArea.cursorPosition;
        var textBefore = editorArea.text.slice(0, pos);
        var m = textBefore.match(/(?:^|\s)([/@][^\s/@]*)$/);
        if (m) {
            const token = m[1];
            const startPos = pos - token.length;
            if (!SnippetsDefault.isInsideExcludedContext(editorArea.text, startPos)) {
                const matches = SnippetsDefault.matchPrefix(backend.snippets, token, isNorgDoc);
                if (matches.length > 0) {
                    snippetTriggerStart = startPos;
                    snippetQuery = token;
                    snippetPopupVisible = true;
                    snippetPopupList.currentIndex = 0;
                    return ;
                }
            }
        }
        snippetPopupVisible = false;
        snippetTriggerStart = -1;
    }

    function applySnippetSuggestion(item) {
        if (!item || snippetTriggerStart < 0)
            return ;

        var pos = editorArea.cursorPosition;
        var start = snippetTriggerStart;
        snippetPopupVisible = false;
        snippetTriggerStart = -1;
        var rendered = SnippetsDefault.renderSnippet(item.template, {
            "noteTitle": backend.currentTitle || "",
            "vaultName": backend.vaultDisplayName(backend.activeVaultIndex)
        });
        editorArea.remove(start, pos);
        editorArea.insert(start, rendered.text);
        editorArea.cursorPosition = start + rendered.cursorOffset;
        editorArea.forceActiveFocus();
    }

    function tryExpandSnippetOnSpace() {
        if (previewMode || editorArea.selectionStart !== editorArea.selectionEnd)
            return false;

        var pos = editorArea.cursorPosition;
        if (pos <= 0 || pos > editorArea.text.length)
            return false;

        var before = editorArea.text.slice(0, pos);
        var m = before.match(/(?:^|\s)([/@][^\s/@]+)$/);
        if (!m)
            return false;

        var token = m[1];
        var startPos = pos - token.length;
        if (SnippetsDefault.isInsideExcludedContext(editorArea.text, startPos))
            return false;

        var exact = SnippetsDefault.findExactMatch(backend.snippets, token, isNorgDoc);
        if (!exact)
            return false;

        snippetPopupVisible = false;
        snippetTriggerStart = -1;
        var rendered = SnippetsDefault.renderSnippet(exact.template, {
            "noteTitle": backend.currentTitle || "",
            "vaultName": backend.vaultDisplayName(backend.activeVaultIndex)
        });
        editorArea.remove(startPos, pos);
        editorArea.insert(startPos, rendered.text);
        editorArea.cursorPosition = startPos + rendered.cursorOffset;
        return true;
    }

    function extractSelectionToNewNote() {
        var raw = (contextSelectedText || "").trim();
        if (!raw && !previewMode && contextSelEnd > contextSelStart)
            raw = editorArea.text.slice(contextSelStart, contextSelEnd).trim();

        if (!raw)
            return ;

        var lb = String.fromCharCode(91);
        var rb = String.fromCharCode(93);
        var lines = raw.split("\n");
        var stripRe = /^[#*\-\s\[\]>|`~_]+/;
        var rawTitle = lines[0].replace(stripRe, "").replace(/[`~*_#]+/g, "").trim();
        if (!rawTitle)
            rawTitle = I18n.trFor("dankNotes", "Note_") + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss");

        if (rawTitle.length > 50)
            rawTitle = rawTitle.slice(0, 50).trim();

        rawTitle = rawTitle.replace(/[\/\\:*?"<>|]/g, "_");
        var isNorg = backend.currentRelPath.toLowerCase().endsWith(".norg");
        var linkText = isNorg ? ("{:$" + "/" + rawTitle + ":}" + lb + rawTitle + rb) : (lb + lb + rawTitle + rb + rb);
        if (!previewMode && contextSelEnd > contextSelStart) {
            editorArea.remove(contextSelStart, contextSelEnd);
            editorArea.insert(contextSelStart, linkText);
        }
        closeTextContextMenu();
        var body = lines.length > 1 ? lines.slice(1).join("\n").trim() : "";
        backend.openOrCreateWiki(rawTitle, true, true, body);
    }

    function insertWikiLinkForPath(relPath) {
        if (!relPath)
            return ;

        var lb = String.fromCharCode(91);
        var rb = String.fromCharCode(93);
        var cleanPath = backend.stripNoteExt(relPath);
        var baseName = cleanPath.split("/").pop();
        var isCurrentNorg = backend.currentRelPath.toLowerCase().endsWith(".norg");
        var linkText = isCurrentNorg ? ("{:$" + "/" + cleanPath + ":}" + lb + baseName + rb) : ((cleanPath === baseName) ? (lb + lb + baseName + rb + rb) : (lb + lb + cleanPath + "|" + baseName + rb + rb));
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
        var lb = String.fromCharCode(91);
        var rb = String.fromCharCode(93);
        var pos = editorArea.cursorPosition;
        var textBefore = editorArea.text.slice(0, pos);
        var lastNl = textBefore.lastIndexOf("\n");
        var linePrefix = textBefore.slice(lastNl + 1);
        var wikiIdx = linePrefix.lastIndexOf(lb + lb);
        var norgIdx = isNorgDoc ? linePrefix.lastIndexOf("{:") : -1;
        if (wikiIdx !== -1 && wikiIdx > norgIdx) {
            const afterWiki = linePrefix.slice(wikiIdx + 2);
            if (afterWiki.indexOf(rb + rb) === -1) {
                linkTriggerStart = lastNl + 1 + wikiIdx;
                linkQuery = afterWiki;
                isNorgTrigger = false;
                linkPopupVisible = true;
                linkPopupList.currentIndex = 0;
                return ;
            }
        } else if (norgIdx !== -1) {
            const afterNorg = linePrefix.slice(norgIdx + 2);
            if (afterNorg.indexOf("}") === -1) {
                linkTriggerStart = lastNl + 1 + norgIdx;
                linkQuery = afterNorg.replace(/^\$\//, "");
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

        var lb = String.fromCharCode(91);
        var rb = String.fromCharCode(93);
        var pos = editorArea.cursorPosition;
        var endPos = pos;
        if (!isNorgTrigger && editorArea.text.slice(pos, pos + 2) === (rb + rb))
            endPos = pos + 2;
        else if (isNorgTrigger && editorArea.text.slice(pos, pos + 2) === ":}")
            endPos = pos + 2;
        else if (isNorgTrigger && editorArea.text.slice(pos, pos + 1) === "}")
            endPos = pos + 1;
        var isCurrentNorg = isNorgTrigger || backend.currentRelPath.toLowerCase().endsWith(".norg");
        var linkText = isCurrentNorg ? ("{:$" + "/" + cleanPath + ":}" + lb + baseName + rb) : ((cleanPath === baseName) ? (lb + lb + baseName + rb + rb) : (lb + lb + cleanPath + "|" + baseName + rb + rb));
        var start = linkTriggerStart;
        linkPopupVisible = false;
        linkTriggerStart = -1;
        editorArea.remove(start, endPos);
        editorArea.insert(start, linkText);
        editorArea.cursorPosition = start + String(linkText).length;
        editorArea.forceActiveFocus();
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
            const idx = plain.indexOf(q, pos);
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
            const curPos = activeEdit.cursorPosition;
            let foundIdx = 0;
            for (let i = 0; i < matches.length; i++) {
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
            const rPrev = previewText.positionToRectangle(m.start);
            const maxPrevScroll = Math.max(0, previewFlick.contentHeight - previewFlick.height);
            previewFlick.contentY = Math.max(0, Math.min(maxPrevScroll, rPrev.y - previewFlick.height * 0.35));
        } else {
            editorArea.select(m.start, m.end);
            const rEd = editorArea.positionToRectangle(m.start);
            const maxEdScroll = Math.max(0, editorFlick.contentHeight - editorFlick.height);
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
        for (let i = 0; i < txt.length; i++) {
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
            spacing: Theme.spacingXS

            DIcon {
                name: "search"
                size: Theme.iconSizeSmall - 2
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
                    text: I18n.trFor("dankNotes", "Find in note (Enter / Shift+Enter)...")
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
                font.family: Theme.monoFontFamily || "monospace"
                color: editorRoot.findMatches.length > 0 ? Theme.surfaceVariantText : Theme.error
            }

            Rectangle {
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                radius: Theme.cornerRadius * 0.5
                color: prevMatchMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: "keyboard_arrow_up"
                    size: Theme.iconSizeSmall - 1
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
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                radius: Theme.cornerRadius * 0.5
                color: nextMatchMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: "keyboard_arrow_down"
                    size: Theme.iconSizeSmall - 1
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
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                radius: Theme.cornerRadius * 0.5
                color: closeFindMouse.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    name: "close"
                    size: Theme.iconSizeSmall - 2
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

    Flickable {
        id: previewFlick

        visible: editorRoot.previewMode
        anchors.top: editorRoot.findBarVisible ? findBar.bottom : parent.top
        anchors.topMargin: editorRoot.findBarVisible ? Theme.spacingXS + 2 : 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        clip: true
        contentWidth: width
        contentHeight: previewText.implicitHeight + Theme.spacingL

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
            text: MdParser.renderMarkdownHtml(editorRoot.backend.currentContent, editorRoot.backend.enableNorg && editorRoot.backend.currentRelPath.toLowerCase().endsWith(".norg"), {
                "codeBg": String(Theme.surfaceContainerHigh),
                "primary": String(Theme.primary),
                "secondary": String(Theme.secondary),
                "success": String(Theme.success || Theme.primary),
                "warning": String(Theme.warning || Theme.primary),
                "error": String(Theme.error),
                "muted": String(Theme.surfaceVariantText),
                "emptyText": I18n.trFor("dankNotes", "Empty note..."),
                "monoFont": String(Theme.monoFontFamily || "monospace")
            })
            onLinkActivated: function(link) {
                if (!link)
                    return ;

                if (link.startsWith("task://")) {
                    const lineNum = parseInt(link.slice(7), 10);
                    if (!isNaN(lineNum))
                        editorRoot.toggleCheckboxAtLine(lineNum);

                } else if (link.startsWith("wiki://")) {
                    const target = decodeURIComponent(link.slice(7));
                    editorRoot.backend.openOrCreateWiki(target, false, false);
                } else {
                    Qt.openUrlExternally(link);
                }
            }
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
                acceptedButtons: Qt.RightButton | Qt.BackButton
                hoverEnabled: true
                cursorShape: previewText.linkAt(mouseX, mouseY) ? Qt.PointingHandCursor : Qt.IBeamCursor
                onPressed: function(mouse) {
                    if (editorRoot.contextMenuVisible && mouse.button !== Qt.RightButton)
                        editorRoot.closeTextContextMenu();

                    if (mouse.button === Qt.BackButton) {
                        editorRoot.backend.goBack();
                        mouse.accepted = true;
                        return ;
                    }
                    if (mouse.button === Qt.RightButton) {
                        const hLink = previewText.linkAt(mouse.x, mouse.y) || "";
                        editorRoot.openTextContextMenu(mouse.x, mouse.y, true, hLink);
                        mouse.accepted = true;
                        return ;
                    }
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
        contentHeight: Math.max(height, editorArea.contentHeight + Theme.spacingL + Theme.spacingXS)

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
                        return (w > 0 && h >= 0 && modelData <= editorArea.length) ? editorArea.positionToRectangle(modelData).y : 0;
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
            font.family: Theme.monoFontFamily || "monospace"
            wrapMode: TextEdit.WordWrap
            selectByMouse: true
            Component.onCompleted: editorRoot.rebuildLineOffsets()
            onTextChanged: {
                editorRoot.rebuildLineOffsets();
                editorRoot.backend.markDirty(text);
                editorRoot.updateLinkAutocomplete();
                editorRoot.updateSnippetAutocomplete();
                if (editorRoot.findBarVisible && editorRoot.findQuery !== "")
                    editorRoot.updateFindMatches(false);

                Qt.callLater(editorRoot.ensureCursorVisible);
            }
            onCursorPositionChanged: {
                editorRoot.updateLinkAutocomplete();
                editorRoot.updateSnippetAutocomplete();
                editorRoot.ensureCursorVisible();
            }
            Keys.onPressed: function(event) {
                if (editorRoot.snippetPopupVisible && editorRoot.snippetSuggestions.length > 0) {
                    if (event.key === Qt.Key_Down) {
                        snippetPopupList.currentIndex = (snippetPopupList.currentIndex + 1) % editorRoot.snippetSuggestions.length;
                        event.accepted = true;
                        return ;
                    } else if (event.key === Qt.Key_Up) {
                        snippetPopupList.currentIndex = (snippetPopupList.currentIndex - 1 + editorRoot.snippetSuggestions.length) % editorRoot.snippetSuggestions.length;
                        event.accepted = true;
                        return ;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Tab) {
                        const chosenSnip = editorRoot.snippetSuggestions[snippetPopupList.currentIndex];
                        if (chosenSnip)
                            editorRoot.applySnippetSuggestion(chosenSnip);

                        event.accepted = true;
                        return ;
                    } else if (event.key === Qt.Key_Escape) {
                        editorRoot.snippetPopupVisible = false;
                        event.accepted = true;
                        return ;
                    }
                }
                if (editorRoot.linkPopupVisible && editorRoot.linkSuggestions.length > 0) {
                    if (event.key === Qt.Key_Down) {
                        linkPopupList.currentIndex = (linkPopupList.currentIndex + 1) % editorRoot.linkSuggestions.length;
                        event.accepted = true;
                        return ;
                    } else if (event.key === Qt.Key_Up) {
                        linkPopupList.currentIndex = (linkPopupList.currentIndex - 1 + editorRoot.linkSuggestions.length) % editorRoot.linkSuggestions.length;
                        event.accepted = true;
                        return ;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Tab) {
                        const chosen = editorRoot.linkSuggestions[linkPopupList.currentIndex];
                        if (chosen)
                            editorRoot.applyLinkSuggestion(chosen.cleanPath, chosen.name);

                        event.accepted = true;
                        return ;
                    } else if (event.key === Qt.Key_Escape) {
                        editorRoot.linkPopupVisible = false;
                        event.accepted = true;
                        return ;
                    }
                }
                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && event.modifiers === Qt.NoModifier) {
                    if (editorRoot.handleSmartEnter()) {
                        event.accepted = true;
                        return ;
                    }
                }
                if (event.text !== "" && !(event.modifiers & Qt.ControlModifier) && !(event.modifiers & Qt.AltModifier)) {
                    if (editorRoot.handleAutoCloseLinkBrackets(event)) {
                        event.accepted = true;
                        return ;
                    }
                }
                if (event.key === Qt.Key_Space && event.modifiers === Qt.NoModifier) {
                    if (editorRoot.tryExpandSnippetOnSpace()) {
                        event.accepted = true;
                        return ;
                    }
                }
                if ((event.modifiers & Qt.AltModifier) && !(event.modifiers & Qt.ControlModifier)) {
                    if (event.key === Qt.Key_Up) {
                        editorRoot.moveSelectedLines(-1);
                        event.accepted = true;
                        return ;
                    }
                    if (event.key === Qt.Key_Down) {
                        editorRoot.moveSelectedLines(1);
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
                    const rDown = editorArea.cursorRectangle;
                    const stepDown = Math.max(80, editorFlick.height - 40);
                    const targetYDown = Math.min(editorArea.contentHeight - 2, rDown.y + stepDown);
                    editorArea.cursorPosition = editorArea.positionAt(rDown.x, targetYDown);
                    editorRoot.ensureCursorVisible();
                    event.accepted = true;
                    return ;
                }
                if (event.key === Qt.Key_PageUp) {
                    const rUp = editorArea.cursorRectangle;
                    const stepUp = Math.max(80, editorFlick.height - 40);
                    const targetYUp = Math.max(0, rUp.y - stepUp);
                    editorArea.cursorPosition = editorArea.positionAt(rUp.x, targetYUp);
                    editorRoot.ensureCursorVisible();
                    event.accepted = true;
                    return ;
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

    Rectangle {
        id: snippetPopup

        visible: !editorRoot.previewMode && !editorRoot.linkPopupVisible && editorRoot.snippetPopupVisible && editorRoot.snippetSuggestions.length > 0
        z: 21
        width: Math.min(340, parent.width - 24)
        height: Math.min(220, snippetPopupList.contentHeight + 8)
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

        DListView {
            id: snippetPopupList

            anchors.fill: parent
            anchors.margins: Theme.spacingXS
            clip: true
            spacing: Theme.spacingXS * 0.5
            model: editorRoot.snippetSuggestions

            delegate: Component {
                Rectangle {
                    id: snippetDelegate

                    required property var modelData
                    required property int index

                    width: ListView.view.width
                    height: 26
                    radius: Theme.cornerRadius * 0.75
                    color: (snippetPopupList.currentIndex === snippetDelegate.index || snipItemMouse.containsMouse) ? Theme.primary : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        StyledText {
                            text: snippetDelegate.modelData.matchedTrigger
                            font.pixelSize: Theme.fontSizeSmall - 1
                            font.family: Theme.monoFontFamily || "monospace"
                            font.weight: Font.Bold
                            color: snippetPopupList.currentIndex === snippetDelegate.index ? Theme.onPrimary : Theme.primary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: snippetDelegate.modelData.label
                            font.pixelSize: Theme.fontSizeSmall - 1
                            color: snippetPopupList.currentIndex === snippetDelegate.index ? Theme.onPrimary : Theme.surfaceText
                            wrapMode: Text.NoWrap
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }

                    }

                    MouseArea {
                        id: snipItemMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: snippetPopupList.currentIndex = snippetDelegate.index
                        onClicked: editorRoot.applySnippetSuggestion(snippetDelegate.modelData)
                    }

                }

            }

        }

    }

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

        DListView {
            id: linkPopupList

            anchors.fill: parent
            anchors.margins: Theme.spacingXS
            clip: true
            spacing: Theme.spacingXS * 0.5
            model: editorRoot.linkSuggestions

            delegate: Component {
                Rectangle {
                    id: linkPopupListDelegate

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
                            color: linkPopupList.currentIndex === linkPopupListDelegate.index ? Theme.onPrimary : Theme.primary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: linkPopupListDelegate.modelData.name
                            font.pixelSize: Theme.fontSizeSmall - 1
                            font.weight: Font.Medium
                            color: linkPopupList.currentIndex === linkPopupListDelegate.index ? Theme.onPrimary : Theme.surfaceText
                            wrapMode: Text.NoWrap
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }

                        StyledText {
                            visible: linkPopupListDelegate.modelData.cleanPath !== linkPopupListDelegate.modelData.name
                            Layout.maximumWidth: 135
                            text: linkPopupListDelegate.modelData.cleanPath
                            font.pixelSize: Theme.fontSizeSmall - 2
                            color: linkPopupList.currentIndex === linkPopupListDelegate.index ? Theme.onPrimary : Theme.surfaceVariantText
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
                        onEntered: linkPopupList.currentIndex = linkPopupListDelegate.index
                        onClicked: editorRoot.applyLinkSuggestion(linkPopupListDelegate.modelData.cleanPath, linkPopupListDelegate.modelData.name)
                    }

                }

            }

        }

    }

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

    Rectangle {
        id: textContextMenu

        readonly property real maxMenuHeight: Math.max(120, editorRoot.height - 16)
        readonly property real desiredHeight: ctxCol.implicitHeight + 12

        visible: editorRoot.contextMenuVisible
        z: 30
        x: editorRoot.contextMenuX
        y: Math.max(8, Math.min(editorRoot.contextClickY, editorRoot.height - height - 8))
        width: 248
        height: Math.min(maxMenuHeight, desiredHeight)
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHighest
        border.color: Theme.primary
        border.width: 1.5
        clip: true

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1.5
            radius: Math.max(0, parent.radius - 1.5)
            color: Theme.surfaceContainer
            opacity: 0.96
        }

        DFlickable {
            id: ctxFlickable

            anchors.fill: parent
            anchors.margins: Theme.spacingXS + 2
            clip: true
            contentWidth: ctxFlickable.width
            contentHeight: ctxCol.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: ctxCol

                width: ctxFlickable.width
                spacing: 2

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
                            text: I18n.trFor("dankNotes", "Open link")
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
                                editorRoot.backend.openOrCreateWiki(decodeURIComponent(lnk.slice(7)), false, false);
                            else
                                Qt.openUrlExternally(lnk);
                        }
                    }

                }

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
                            text: I18n.trFor("dankNotes", "Cut")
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
                            text: I18n.trFor("dankNotes", "Copy")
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
                            text: I18n.trFor("dankNotes", "Paste")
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
                            text: I18n.trFor("dankNotes", "Insert date and time")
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
                            text: I18n.trFor("dankNotes", "Select all")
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

                Rectangle {
                    visible: editorRoot.contextSelectedText !== ""
                    width: parent.width
                    height: 1
                    color: Theme.outlineVariant
                    opacity: 0.5
                }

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
                            text: I18n.trFor("dankNotes", "Find in note")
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
                            text: I18n.trFor("dankNotes", "Search in vault")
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
                            text: I18n.trFor("dankNotes", "Extract to new note")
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

                Rectangle {
                    visible: !editorRoot.previewMode && editorRoot.contextSelectedText !== ""
                    width: parent.width
                    height: 28
                    radius: Theme.cornerRadius * 0.6
                    color: ctxFmtHeaderMouse.containsMouse ? Theme.primary : Theme.surfaceContainerHigh

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        DIcon {
                            name: "format_bold"
                            size: 14
                            color: ctxFmtHeaderMouse.containsMouse ? Theme.onPrimary : Theme.primary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: I18n.trFor("dankNotes", "Formatting")
                            font.pixelSize: Theme.fontSizeSmall - 1
                            font.weight: Font.Medium
                            color: ctxFmtHeaderMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                        }

                        DIcon {
                            name: editorRoot.contextFormatExpanded ? "expand_less" : "expand_more"
                            size: 14
                            color: ctxFmtHeaderMouse.containsMouse ? Theme.onPrimary : Theme.surfaceVariantText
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

                Column {
                    visible: !editorRoot.previewMode && editorRoot.contextSelectedText !== "" && editorRoot.contextFormatExpanded
                    width: parent.width
                    spacing: 2

                    Repeater {
                        model: [{
                            "kind": "bold",
                            "icon": "format_bold",
                            "label": I18n.trFor("dankNotes", "Bold")
                        }, {
                            "kind": "italic",
                            "icon": "format_italic",
                            "label": I18n.trFor("dankNotes", "Italic")
                        }, {
                            "kind": "code",
                            "icon": "code",
                            "label": I18n.trFor("dankNotes", "Monospace code")
                        }, {
                            "kind": "quote",
                            "icon": "format_quote",
                            "label": I18n.trFor("dankNotes", "Quote")
                        }, {
                            "kind": "task",
                            "icon": "check_box",
                            "label": I18n.trFor("dankNotes", "Task list")
                        }, {
                            "kind": "wikilink",
                            "icon": "link",
                            "label": I18n.trFor("dankNotes", "Format as [[link]]")
                        }]

                        Rectangle {
                            id: fmtDelegate

                            required property var modelData
                            required property int index

                            width: parent.width
                            height: 27
                            radius: Theme.cornerRadius * 0.6
                            color: fmtItemMouse.containsMouse ? Theme.primary : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 8
                                spacing: 8

                                DIcon {
                                    name: fmtDelegate.modelData.icon
                                    size: 13
                                    color: fmtItemMouse.containsMouse ? Theme.onPrimary : Theme.primary
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: fmtDelegate.modelData.label
                                    font.pixelSize: Theme.fontSizeSmall - 1
                                    color: fmtItemMouse.containsMouse ? Theme.onPrimary : Theme.surfaceText
                                }

                            }

                            MouseArea {
                                id: fmtItemMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: editorRoot.applyContextFormat(fmtDelegate.modelData.kind)
                            }

                        }

                    }

                }

            }

        }

    }

}

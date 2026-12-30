import QtQuick
import Quickshell
import Quickshell.Io
import "SnippetsDefault.js" as SnippetsDefault
import qs.Common

Item {
    id: store

    readonly property string snippetsFilePath: (Quickshell.env("HOME") || "/tmp") + "/.config/DankMaterialShell/danknotes-snippets.json"
    property var userSnippets: []
    readonly property var snippets: SnippetsDefault.mergeSnippets(userSnippets)
    required property var pluginRoot
    property var localOverrides: ({
    })
    readonly property string defaultCustomScripts: [I18n.trFor("dankNotes", "Copy note to clipboard") + ' | dms cl copy < "$FILE"', I18n.trFor("dankNotes", "Copy file path") + ' | printf "%s" "$FILE" | dms cl copy'].join("\n")
    readonly property string defaultNoteTemplate: I18n.trFor("dankNotes", "Note_%Y-%m-%d_%H-%M-%S")
    readonly property var vaults: {
        var raw = getSetting("vaults", null);
        var res = new Array();
        if (Array.isArray(raw) && raw.length > 0) {
            for (let i = 0; i < raw.length; i++) {
                const item = raw[i];
                if (item && typeof item === "object") {
                    const p = (typeof item.path === "string" && item.path.trim() !== "") ? item.path.trim() : "~/Notes";
                    const t = (typeof item.template === "string" && item.template.trim() !== "") ? item.template.trim() : defaultNoteTemplate;
                    const ln = (typeof item.lastNote === "string") ? item.lastNote : "";
                    const pin = Array.isArray(item.pinned) ? item.pinned.slice() : new Array();
                    res.push({
                        "path": p,
                        "template": t,
                        "lastNote": ln,
                        "pinned": pin
                    });
                }
            }
        }
        if (res.length === 0) {
            const legacyPath = getSetting("vaultPath", "~/Notes");
            const legacyTpl = getSetting("noteNameTemplate", defaultNoteTemplate);
            const legacyLast = getSetting("lastNote", "");
            res.push({
                "path": (typeof legacyPath === "string" && legacyPath.trim() !== "") ? legacyPath.trim() : "~/Notes",
                "template": (typeof legacyTpl === "string" && legacyTpl.trim() !== "") ? legacyTpl.trim() : defaultNoteTemplate,
                "lastNote": (typeof legacyLast === "string") ? legacyLast : "",
                "pinned": new Array()
            });
        }
        return res;
    }
    readonly property int activeVaultIndex: {
        var idx = parseInt(getSetting("activeVaultIndex", 0));
        if (isNaN(idx) || idx < 0 || idx >= vaults.length)
            return 0;

        return idx;
    }
    readonly property var activeVault: vaults[activeVaultIndex] || vaults[0]
    property var expandedVaults: ({
        "0": true
    })
    readonly property string vaultDisplayMode: {
        var m = getSetting("vaultDisplayMode", "pill");
        return (m === "tree_roots" || m === "anchors" || m === "pill_anchors") ? "tree_roots" : "pill";
    }
    readonly property string vaultPath: activeVault.path
    readonly property string noteNameTemplate: activeVault.template
    readonly property string savedLastNote: activeVault.lastNote
    readonly property var pinnedNotes: activeVault.pinned || new Array()
    readonly property string panelSide: getSetting("openOnLeft", false) === true ? "left" : "right"
    readonly property bool windowMode: getSetting("windowMode", false) === true
    readonly property bool shiftFocusedWindow: getSetting("shiftFocusedWindow", true) === true
    readonly property bool saveOnClose: getSetting("saveOnClose", true) === true
    readonly property bool closeOnFocusLost: getSetting("closeOnFocusLost", false) === true
    readonly property bool enableNorg: getSetting("enableNorg", false) === true
    readonly property bool wrapTreeNames: getSetting("wrapTreeNames", false) === true
    readonly property bool startInPreview: getSetting("startInPreview", false) === true
    readonly property bool savedLastPreviewMode: getSetting("lastPreviewMode", false) === true
    readonly property bool showTooltips: getSetting("showTooltips", true) === true
    readonly property int panelWidth: {
        var v = parseInt(getSetting("panelWidth", 760));
        return (!isNaN(v) && v >= 460 && v <= 1600) ? v : 760;
    }
    readonly property int windowWidth: {
        var v = parseInt(getSetting("windowWidth", panelWidth));
        return (!isNaN(v) && v >= 460 && v <= 1600) ? v : panelWidth;
    }
    readonly property int windowHeight: {
        var v = parseInt(getSetting("windowHeight", 720));
        return (!isNaN(v) && v >= 380 && v <= 1600) ? v : 720;
    }
    readonly property int sidebarWidth: {
        var v = parseInt(getSetting("sidebarWidth", 165));
        return (!isNaN(v) && v >= 60 && v <= 450) ? v : 165;
    }
    readonly property int editorFontSize: {
        var v = parseInt(getSetting("editorFontSize", 14));
        return (!isNaN(v) && v >= 10 && v <= 32) ? v : 14;
    }
    readonly property int previewZoom: {
        var v = parseInt(getSetting("previewZoom", 100));
        return (!isNaN(v) && v >= 50 && v <= 250) ? v : 100;
    }
    readonly property string rawCustomScripts: getSetting("customScripts", defaultCustomScripts)
    readonly property string resolvedVaultDir: resolvePath(vaultPath)
    readonly property var allResolvedVaultDirs: {
        var arr = new Array();
        for (let i = 0; i < vaults.length; i++) {
            arr.push(resolvePath(vaults[i].path));
        }
        return arr;
    }
    readonly property var parsedCustomScripts: {
        var lines = rawCustomScripts.split("\n");
        var res = new Array();
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (!line || line.startsWith("#"))
                continue;

            const idx = line.indexOf("|");
            if (idx > 0) {
                const label = line.slice(0, idx).trim();
                const cmd = line.slice(idx + 1).trim();
                if (label && cmd)
                    res.push({
                    "label": label,
                    "cmd": cmd
                });

            }
        }
        return res;
    }

    function parseUserSnippets(rawText) {
        var txt = String(rawText || "").trim();
        if (!txt) {
            userSnippets = [];
            return ;
        }
        try {
            const parsed = JSON.parse(txt);
            if (Array.isArray(parsed)) {
                userSnippets = parsed;
            } else {
                console.warn("DankNotes: danknotes-snippets.json root must be a JSON array");
                userSnippets = [];
            }
        } catch (e) {
            console.warn("DankNotes: failed to parse danknotes-snippets.json:", e);
            userSnippets = [];
        }
    }

    function openSnippetsFile() {
        var starter = JSON.stringify([{
            "_help": "Custom DankNotes snippets. Fields: trigger (comma-separated aliases allowed, e.g. '/meeting, /встреча'), label, template (all formats) OR templates: { md, norg }, disabled: true (to hide built-in triggers).",
            "_variables": "$DATE, $TIME, $NOW, $YEAR, $MONTH, $DAY, $WEEKDAY, $NOTE_TITLE, $VAULT, $CURSOR",
            "trigger": "/help",
            "disabled": true
        }, {
            "trigger": "/sig, @sig",
            "label": "Custom signature",
            "template": "\n--\n$DATE $TIME $CURSOR"
        }, {
            "trigger": "/meeting, /встреча",
            "label": "Meeting notes template",
            "templates": {
                "md": "## Meeting ($DATE)\n- Attendees: $CURSOR\n- Notes:\n",
                "norg": "** Meeting ($DATE)\n- Attendees: $CURSOR\n- Notes:\n"
            }
        }], null, 2) + "\n";
        var cmd = 'mkdir -p "$(dirname "$1")" && [ -f "$1" ] || printf "%s" "$2" > "$1"; ' + 'if [ -n "$TERMINAL" ] && command -v "${EDITOR:-nvim}" >/dev/null 2>&1; then ' + '  "$TERMINAL" -e "${EDITOR:-nvim}" "$1" & ' + 'else ' + '  xdg-open "$1" >/dev/null 2>&1 & ' + 'fi';
        openSnippetsProc.command = ["sh", "-c", cmd, "sh", snippetsFilePath, starter];
        openSnippetsProc.running = true;
    }

    function isVaultExpanded(idx) {
        if (idx === activeVaultIndex && expandedVaults[String(idx)] === undefined)
            return true;

        return !!expandedVaults[String(idx)];
    }

    function toggleVaultExpanded(idx) {
        var next = Object.assign({
        }, expandedVaults);
        var key = String(idx);
        if (isVaultExpanded(idx))
            next[key] = false;
        else
            next[key] = true;
        expandedVaults = next;
    }

    function ensureVaultExpanded(idx) {
        var next = Object.assign({
        }, expandedVaults);
        next[String(idx)] = true;
        expandedVaults = next;
    }

    function resolvePath(rawPath) {
        var home = Quickshell.env("HOME") || "/tmp";
        var p = (rawPath || "~/Notes").trim();
        if (p === "~")
            return home;

        if (p.startsWith("~/"))
            return home + "/" + p.slice(2);

        return p;
    }

    function vaultDisplayName(idx) {
        var v = vaults[idx];
        if (!v || !v.path)
            return "Notes";

        var clean = v.path.replace(new RegExp("/+$"), "");
        if (clean === "" || clean === "~")
            return "Home";

        var parts = clean.split("/");
        return parts[parts.length - 1] || "Notes";
    }

    function getSetting(key, fallback) {
        if (localOverrides.hasOwnProperty(key))
            return localOverrides[key];

        if (pluginRoot && pluginRoot.pluginData && pluginRoot.pluginData[key] !== undefined)
            return pluginRoot.pluginData[key];

        return fallback;
    }

    function updateSetting(key, val) {
        if (key === "vaultPath") {
            updateVaultField(activeVaultIndex, "path", val);
            return ;
        }
        if (key === "noteNameTemplate") {
            updateVaultField(activeVaultIndex, "template", val);
            return ;
        }
        if (key === "lastNote") {
            updateVaultField(activeVaultIndex, "lastNote", val);
            return ;
        }
        var next = ({
        });
        for (const k in localOverrides) {
            next[k] = localOverrides[k];
        }
        next[key] = val;
        localOverrides = next;
        try {
            if (pluginRoot && pluginRoot.pluginService && typeof pluginRoot.pluginService.savePluginData === "function")
                pluginRoot.pluginService.savePluginData("dankNotes", key, val);

        } catch (e) {
        }
    }

    function saveVaultsList(nextList) {
        var cleanList = new Array();
        for (let i = 0; i < nextList.length; i++) {
            const item = nextList[i];
            cleanList.push({
                "path": (item.path || "~/Notes").trim() || "~/Notes",
                "template": (item.template || defaultNoteTemplate).trim() || defaultNoteTemplate,
                "lastNote": item.lastNote || "",
                "pinned": Array.isArray(item.pinned) ? item.pinned.slice() : new Array()
            });
        }
        if (cleanList.length === 0)
            cleanList.push({
            "path": "~/Notes",
            "template": defaultNoteTemplate,
            "lastNote": "",
            "pinned": new Array()
        });

        updateSetting("vaults", cleanList);
        if (activeVaultIndex >= cleanList.length)
            updateSetting("activeVaultIndex", cleanList.length - 1);

    }

    function updateVaultField(idx, field, val) {
        if (idx < 0 || idx >= vaults.length)
            return ;

        var copy = new Array();
        for (let i = 0; i < vaults.length; i++) {
            const cur = vaults[i];
            copy.push({
                "path": cur.path,
                "template": cur.template,
                "lastNote": cur.lastNote,
                "pinned": Array.isArray(cur.pinned) ? cur.pinned.slice() : new Array()
            });
        }
        copy[idx][field] = val;
        saveVaultsList(copy);
    }

    function addVault(pathVal, templateVal) {
        var copy = new Array();
        for (let i = 0; i < vaults.length; i++) {
            copy.push(vaults[i]);
        }
        copy.push({
            "path": (pathVal || "").trim() || "~/Notes/NewVault",
            "template": (templateVal || "").trim() || defaultNoteTemplate,
            "lastNote": "",
            "pinned": new Array()
        });
        saveVaultsList(copy);
    }

    function removeVault(idx) {
        if (vaults.length <= 1 || idx < 0 || idx >= vaults.length)
            return ;

        var copy = new Array();
        for (let i = 0; i < vaults.length; i++) {
            if (i !== idx)
                copy.push(vaults[i]);

        }
        var nextActive = activeVaultIndex;
        if (idx < activeVaultIndex)
            nextActive = activeVaultIndex - 1;
        else if (nextActive >= copy.length)
            nextActive = copy.length - 1;
        saveVaultsList(copy);
        if (nextActive !== activeVaultIndex)
            updateSetting("activeVaultIndex", nextActive);

    }

    function setActiveVaultIndex(idx) {
        if (idx < 0 || idx >= vaults.length || idx === activeVaultIndex)
            return false;

        updateSetting("activeVaultIndex", idx);
        return true;
    }

    function isNotePinned(relPath, vaultIdx) {
        var idx = (vaultIdx !== undefined && vaultIdx >= 0) ? vaultIdx : activeVaultIndex;
        var v = vaults[idx];
        if (!v || !Array.isArray(v.pinned) || !relPath)
            return false;

        return v.pinned.indexOf(relPath) !== -1;
    }

    function togglePinNote(relPath, vaultIdx) {
        var idx = (vaultIdx !== undefined && vaultIdx >= 0) ? vaultIdx : activeVaultIndex;
        var v = vaults[idx];
        if (!v || !relPath)
            return ;

        var currentPins = Array.isArray(v.pinned) ? v.pinned.slice() : new Array();
        var pos = currentPins.indexOf(relPath);
        if (pos !== -1)
            currentPins.splice(pos, 1);
        else
            currentPins.push(relPath);
        updateVaultField(idx, "pinned", currentPins);
    }

    function renamePinnedPath(oldPath, newPath, isFolder) {
        var v = vaults[activeVaultIndex];
        if (!v || !Array.isArray(v.pinned) || v.pinned.length === 0)
            return ;

        var changed = false;
        var nextPins = new Array();
        for (let i = 0; i < v.pinned.length; i++) {
            const p = v.pinned[i];
            if (!isFolder && p === oldPath) {
                nextPins.push(newPath);
                changed = true;
            } else if (isFolder && p.startsWith(oldPath + "/")) {
                nextPins.push(newPath + p.slice(oldPath.length));
                changed = true;
            } else {
                nextPins.push(p);
            }
        }
        if (changed)
            updateVaultField(activeVaultIndex, "pinned", nextPins);

    }

    function removePinnedPath(targetPath, isFolder) {
        var v = vaults[activeVaultIndex];
        if (!v || !Array.isArray(v.pinned) || v.pinned.length === 0)
            return ;

        var changed = false;
        var nextPins = new Array();
        for (let i = 0; i < v.pinned.length; i++) {
            const p = v.pinned[i];
            if ((!isFolder && p === targetPath) || (isFolder && (p === targetPath || p.startsWith(targetPath + "/"))))
                changed = true;
            else
                nextPins.push(p);
        }
        if (changed)
            updateVaultField(activeVaultIndex, "pinned", nextPins);

    }

    visible: false

    FileView {
        id: snippetsFileView

        path: store.snippetsFilePath
        watchChanges: true
        onLoaded: store.parseUserSnippets(text())
        onFileChanged: reload()
        onLoadFailed: function(error) {
            // Файл ещё не создан пользователем — используем только SnippetsDefault.js
            store.userSnippets = [];
        }
    }

    Process {
        id: openSnippetsProc
    }

}

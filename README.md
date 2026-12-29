# DankNotes

## 📸 Screenshots

| Preview & Checklists | Editor & Wiki-Links | Collapsible Settings |
| :---: | :---: | :---: |
| ![Preview Mode](screenshots/preview.png) | ![Editor Mode](screenshots/editor.png) | ![Settings View](screenshots/settings.png) |

**English** | [Русская версия (README_RU.md)](README_RU.md)

A fast, minimalist Obsidian / Neorg-inspired note organizer plugin for **Dux Modular Shell (DMS)** built with Quickshell and Qt Quick.

Supports local Markdown (`.md`) and Neorg (`.norg`) files, multiple vaults, pinned notes, bidirectional wiki-links, interactive task checklists, instant global full-text search, Vim-style keyboard navigation, custom shell commands, localization, and two universal window modes for any Wayland compositor (**Niri**, **Hyprland**, **Sway**, **River**, etc.).

---

## Features

* **Two Universal Window Modes (Zero Compositor Config Edits)**:
  * **Side Drawer (`wlr-layer-shell`)** — docks to the left or right edge of the screen. Includes a **Shift Focused Window** toggle (`ExclusionMode.Auto` to push tiled windows aside instead of overlapping them, or `ExclusionMode.Ignore` to float on top).
  * **Compositor Window (`xdg-shell`)** — a standard XDG window (`title: "DankNotes"`) managed natively by your window manager, supporting mouse resizing and custom `window-rule` setups.
* **Multi-Vault Support & Pinned Notes**:
  * Manage multiple independent note vaults, each with its own quick-note filename template and pinned favorites list.
  * Switch between a compact **Selector** pill or a unified multi-root **Tree** view (`Alt + V` cycles through vaults).
  * Nested vaults are automatically excluded from parent file trees and backlinks.
  * **Global Search (`Ctrl + B`)**: searches across all configured vaults simultaneously with vault badges, instant note previewing, and `Esc` restoration to your previous note and vault.
  * **Pinned Notes (`Alt + P`)**: pin favorite notes to the top of the file tree per vault via shortcut or the hover star icon.
* **Markdown & Neorg Support**:
  * Built-in live RichText preview rendering for `.md` and `.norg` (`{:/path:}[Label]`).
  * **Interactive Checklists**: click checkboxes (`- [ ]` / `- [x]` or `- ( )` / `- (x)`) directly in preview mode to toggle task completion.
  * **Vim-style Preview Mode**: option to always open notes in read-only preview mode (press `Insert` or `i` to edit), or remember the last active mode.
* **Smart Editor & Context Actions**:
  * **Smart Lists (`Enter`)**: automatically continues bullet (`-`, `*`, `+`), numbered (`1.`), and task (`- [ ]`, `- ( )`) lists; pressing `Enter` on an empty list marker cleanly ends the list.
  * **Auto-Closing Link Brackets**: typing `[[` or `{:` automatically closes brackets (`[[]]` / `{::}`) and places the cursor inside.
  * **Line Reordering (`Alt + ↑` / `Alt + ↓`)**: move the current line or selected block up and down.
  * **Snippets & Autocomplete (`/` or `@`)**: type `/` or `@` to open a format-aware snippet popup (`/todo`, `/code`, `/hr`, `/callout`, `/daily`, `/date`, etc.) or press `Space` to expand immediately; customize or override snippets in `~/.config/DankMaterialShell/danknotes-snippets.json`.
  * **In-Note Find (`Ctrl + F`)** and a rich right-click context menu (formatting tools, extract selection to a new note, search in vault).
* **Bidirectional Wiki-Links & Backlinks**:
  * Autocomplete popup when typing `[[` or `{:`.
  * Quick link insertion from the file tree via `Ctrl + Left Click`.
  * Click internal wiki-links or external URLs directly in preview mode (clicking a link to a non-existent note prompts for confirmation before creating it).
  * **Backlinks** bar in the footer showing all notes referencing the current file.
* **Polished UI & Localization**:
  * Header action buttons with localized tooltips showing keyboard shortcuts (can be toggled in settings).
  * Clickable **unsaved changes indicator** dot next to the note title.
  * Collapsible settings sections and multi-language interface support (`translations/`).
* **Custom Shell Commands**:
  * Dropdown menu in the footer to run custom shell commands (e.g., `git sync`, copy to clipboard, open in `nvim`) directly from the UI.

---

## Requirements

* **DankMaterialShell (DMS)** / Quickshell (Qt 6.8+)
* **Python 3** (used for scanning vault trees, global search, and resolving backlinks)
* **Wayland compositors:** Built on standard DMS/Quickshell APIs (CompositorService, wlr-layer-shell, xdg-shell) for Niri, Hyprland, Sway, and River (primarily developed and tested on Niri).

---

## Installation

1. Clone or copy the plugin folder into your DMS plugins directory:

   ```bash
   git clone https://github.com/iamonefm/DankNotes ~/.config/dms/plugins/DankNotes
   ```

2. Load the plugin via IPC or restart DMS:

   ```bash
   dms ipc call plugins load dankNotes
   ```

3. *(Optional)* Add the plugin widget to **DankBar** in DMS settings or bind its IPC commands to hotkeys in your compositor config.

---

## Compositor Integration (IPC & Window Rules)

The plugin registers the `dankNotes` target on the DMS IPC bus.

### Keybindings (Example for `~/.config/niri/config.kdl`)

```kdl
binds {
    // Toggle notes panel / window
    Mod+O { spawn "dms" "ipc" "call" "dankNotes" "toggle"; }

    // Create a quick note from template
    Mod+Shift+O { spawn "dms" "ipc" "call" "dankNotes" "quickNote"; }
}
```

Available IPC methods:

* `dms ipc call dankNotes toggle` — toggle visibility
* `dms ipc call dankNotes open` — open
* `dms ipc call dankNotes close` — close
* `dms ipc call dankNotes toggleSidebar` — show/hide the file tree sidebar
* `dms ipc call dankNotes quickNote` — open and immediately create a timestamped quick note

### Optional Rules for "Compositor Window" Mode

In **Side Drawer (`wlr-layer-shell`)** mode, screen edge placement and active window shifting work automatically across all compositors. If you enable **Open as a separate compositor window**, the plugin spawns a standard XDG window titled `"DankNotes"`, which you can customize with native rules:

* **Niri (`~/.config/niri/config.kdl`)**:

  ```kdl
  window-rule {
      match title="^DankNotes$"
      open-floating true
      default-floating-position x=16 y=16 relative-to="top-right"
      geometry-corner-radius 12
      clip-to-geometry true
  }
  ```

* **Hyprland (untested)(`~/.config/hypr/hyprland.conf`)**:

  ```ini
  windowrulev2 = float, title:^(DankNotes)$
  windowrulev2 = move 100%-w-16 48, title:^(DankNotes)$
  ```

* **Sway (untested)(`~/.config/sway/config`)**:

  ```swayconfig
  for_window [title="^DankNotes$"] floating enable
  ```

---

## Keyboard Shortcuts

### Navigation & Focus

| Shortcut | Action |
| :--- | :--- |
| `Ctrl + →` | Focus text area (preview or editor) |
| `Ctrl + ←` | Return focus to file tree (reveals sidebar if hidden) |
| `Ctrl + Tab` / `Alt + B` | Toggle file tree sidebar visibility |
| `Ctrl + 1` / `Esc` | Focus file tree / close active popups, find bar, and dialogs |
| `Alt + ←` / `Mouse Back` | Navigate back in note history |
| `Alt + V` | Cycle to the next configured vault |

### Preview & Vim Navigation

| Shortcut | Action |
| :--- | :--- |
| `Insert` / `Ctrl + E` | Toggle **Preview ↔ Edit** mode |
| `i` *(in preview)* | Switch to Edit mode |
| `↑` / `↓` or `j` / `k` *(in preview)* | Navigate up/down through notes in the tree |
| `Ctrl + ↑` / `Ctrl + ↓` *(in preview)* | Smooth scroll note content |
| `PageUp` / `PageDown` / `Space` | Page scroll in preview and editor |
| `Ctrl + +` / `Ctrl + -` / `Ctrl + 0` | Zoom preview or adjust editor font size |

### Editing, Search & Files

| Shortcut | Action |
| :--- | :--- |
| `Ctrl + F` | Find text inside the current note |
| `Ctrl + B` | Search by file names and note contents across all vaults |
| `Alt + ↑` / `Alt + ↓` *(in editor)* | Move current line or selected block up/down |
| `Enter` *(in list/task)* | Continue list item or exit list on empty marker |
| `@date` / `@time` / `@now` + `Space` | Insert current date/time stamp |
| `Ctrl + N` | Create a new note or folder (append `/` for a folder) |
| `Ctrl + Shift + N` | Create a quick note using the filename template |
| `Alt + P` | Pin or unpin the selected/current note |
| `F2` | Rename current note or focused folder |
| `Ctrl + Shift + M` | Move current note or folder to another directory |
| `Ctrl + Shift + Delete` → `Enter` | Delete current note (with confirmation) |
| `Ctrl + S` | Force save current note |
| `Ctrl + M` | Expand panel/window to 80% screen width / restore size |
| `[[` or `{:` *(in editor)* | Trigger wiki-link autocomplete (with auto-closing brackets) |
| `Ctrl + Click` on a file in tree | Insert a wiki-link to that note at cursor |
| `/todo` / `/code` / `/date` + `Space` (or `/` popup) | Expand Markdown/Neorg snippet at cursor |

---

## Settings

Click the **gear icon** in the bottom-left corner to access organized, collapsible settings sections and the built-in shortcut cheat sheet:

* **General & Storage** — Multi-vault list (folder paths & quick-note templates), Selector/Tree display mode, Neorg (`.norg`) support, and Save on Close behavior.
* **Editor & Preview** — Default preview mode (Vim), editor font size, and preview zoom level.
* **Window & Interface** — Side drawer alignment (left/right), Shift Focused Window (`ExclusionMode.Auto`), separate compositor window mode, header tooltips toggle, long name wrapping in file tree, and panel/sidebar widths.
* **Custom Commands** — `Label | shell-command` entries available in the bottom-right **Commands** menu.
* **Keyboard Shortcuts** — Built-in interactive hotkey reference.

---

## 🌍 Localization

DankNotes follows your DankMaterialShell system locale automatically. Out of the box, the interface is translated into:

* **English** (default)
* **Russian** (`translations/ru.json`)
* **German** (`translations/de.json`)
* **Spanish** (`translations/es.json`)
* **Simplified Chinese** (`translations/zh_CN.json`)

Want to add another language? Copy `translations/ru.json` to `translations/<locale>.json`, replace the translated values while keeping the original English keys intact, and submit a Pull Request!

---

## Project Structure

```text
DankNotes/
├── plugin.json             # DMS plugin metadata
├── BarWidget.qml           # DankBar panel widget
├── Widget.qml              # Main component, window modes, header tooltips, and footer
├── VaultBackend.qml        # Public backend facade connecting storage, tree, and file I/O
├── VaultSettingsStore.qml  # Settings persistence, multi-vault config, and pinned notes
├── VaultTreeEngine.qml     # Tree scanning, nested vault exclusion, global search, and backlinks
├── VaultNoteIO.qml         # Note read/write/create/rename/delete operations and history
├── FileTreeSidebar.qml     # Multi-vault selector/tree, pinned notes, and search bar
├── NoteEditorArea.qml      # Line-numbered editor, smart lists, find bar, and preview
├── MarkdownParser.js       # Markdown and Neorg to RichText HTML converter
├── SettingsView.qml        # Collapsible settings sections and hotkey cheat sheet
├── SnippetsDefault.js      # Built-in Markdown/Neorg snippets, token renderer, and JSON merger
└── translations/           # Localization dictionaries (ru.json, de.json, es.json, zh_CN.json)
```

---

## License

MIT

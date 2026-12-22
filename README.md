# DankNotes

**English** | [Русская версия (README_RU.md)](README_RU.md)

A fast, minimalist Obsidian / Neorg-inspired note organizer plugin for **DankMaterialShell (DMS)** built with Quickshell and Qt Quick.

Supports local Markdown (`.md`) and Neorg (`.norg`) files, bidirectional wiki-links, instant full-text search, Vim-style keyboard navigation, custom shell commands, and two universal window modes for any Wayland compositor (**Niri**, **Hyprland**, **Sway**, **River**, etc.).

---

## Features

* **Two Universal Window Modes (Zero Compositor Config Edits)**:
  * **Side Drawer (`wlr-layer-shell`)** — docks to the left or right edge of the screen. Includes a **Shift Focused Window** toggle (`ExclusionMode.Auto` to push tiled windows aside instead of overlapping them, or `ExclusionMode.Ignore` to float on top).
  * **Compositor Window (`xdg-shell`)** — a standard XDG window (`title: "DankNotes"`) managed natively by your window manager, supporting mouse resizing and custom `window-rule` setups.
* **Markdown & Neorg Support**:
  * Built-in live RichText preview rendering for `.md` and `.norg` (`{:/path:}[Label]`).
  * **Vim-style Preview Mode**: option to always open notes in read-only preview mode (press `Insert` or `i` to edit), or remember the last active mode.
* **Bidirectional Wiki-Links & Backlinks**:
  * Autocomplete popup when typing `[[` or `{:`.
  * Quick link insertion from the file tree via `Ctrl + Left Click`.
  * Open internal wiki-links and external URLs via `Alt + Left Click` in preview mode.
  * **Backlinks** bar in the footer showing all notes referencing the current file.
* **Full Keyboard Control**:
  * Switch focus between the file tree and the editor/preview using `Ctrl + ←` and `Ctrl + →` with a visual focus flash indicator.
  * Browse notes up/down (`↑` / `↓` or `j` / `k`) directly from preview mode.
  * Navigation history (`Alt + ←` or mouse Back button).
* **Custom Shell Commands**:
  * Dropdown menu in the footer to run custom shell commands (e.g., `git sync`, copy to clipboard, open in `nvim`) directly from the UI.

---

## Requirements

* **DankMaterialShell (DMS)** / Quickshell (Qt 6.8+)
* **Python 3** (used for scanning the vault tree and resolving backlinks)
* Any Wayland compositor supporting `wlr-layer-shell` and `xdg-shell` (Niri, Hyprland, Sway, River, etc.)

---

## Installation

1. Clone or copy the plugin folder into your DMS plugins directory:

   ```bash
   git clone https://github.com/<your-username>/DankNotes.git ~/.config/dms/plugins/DankNotes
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

* **Hyprland (`~/.config/hypr/hyprland.conf`)**:

  ```ini
  windowrulev2 = float, title:^(DankNotes)$
  windowrulev2 = move 100%-w-16 48, title:^(DankNotes)$
  ```

* **Sway (`~/.config/sway/config`)**:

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
| `Ctrl + 1` / `Esc` | Focus file tree / close active popups and dialogs |
| `Alt + ←` / `Mouse Back` | Navigate back in note history |

### Preview & Vim Navigation

| Shortcut | Action |
| :--- | :--- |
| `Insert` / `Ctrl + E` | Toggle **Preview ↔ Edit** mode |
| `i` *(in preview)* | Switch to Edit mode |
| `↑` / `↓` or `j` / `k` *(in preview)* | Navigate up/down through notes in the tree |
| `Ctrl + ↑` / `Ctrl + ↓` *(in preview)* | Smooth scroll note content |
| `PageUp` / `PageDown` / `Space` | Page scroll in preview and editor |

### Files, Folders & Links

| Shortcut | Action |
| :--- | :--- |
| `Ctrl + N` | Create a new note or folder (append `/` for a folder) |
| `Ctrl + Shift + N` | Create a quick note using the filename template |
| `Ctrl + B` | Search by file names and note contents |
| `F2` | Rename current note or focused folder |
| `Ctrl + Shift + M` | Move current note or folder to another directory |
| `Ctrl + Shift + Delete` → `Enter` | Delete current note (with confirmation) |
| `Ctrl + S` | Force save current note |
| `Ctrl + M` | Expand panel/window to 80% screen width / restore size |
| `[[` or `{:` *(in editor)* | Trigger wiki-link autocomplete |
| `Ctrl + Click` on a file in tree | Insert a wiki-link to that note at cursor |
| `Alt + Click` on a link in preview | Open internal `[[wiki-link]]` or external URL |

---

## Settings

Click the **gear icon** in the bottom-left corner to access all settings and the built-in shortcut cheat sheet:

* **Vault Path** — directory storing your notes (defaults to `~/Notes`).
* **Quick Note Template** — filename format for `Ctrl + Shift + N`.
* **Neorg Support (`.norg`)** — enable `.norg` file discovery, creation, and preview syntax parsing.
* **Always Start in Preview Mode (Vim)** — choose default opening mode.
* **Open Panel on Left** — dock to the left or right edge of the screen.
* **Shift Focused Window** — push tiled windows aside when opening the drawer (`ExclusionMode.Auto`) instead of overlapping them.
* **Open as Separate Compositor Window** — switch between the LayerShell drawer and a standard XDG window.
* **Save on Close** — automatically write pending changes when closing or switching notes.
* **Panel & Sidebar Width** — fine-tune dimensions in pixels.
* **Custom Commands** — list of `Label | shell-command` entries available in the bottom-right **Commands** menu.

---

## Project Structure

```text
DankNotes/
├── manifest.json         # DMS plugin metadata
├── Widget.qml            # Main component, window modes, shortcuts, and footer
├── VaultBackend.qml      # Filesystem operations, autosave, search, and backlinks
├── FileTreeSidebar.qml   # Folder/file tree and search bar
├── NoteEditorArea.qml    # Line-numbered editor, link autocomplete, and preview
├── MarkdownParser.js     # Markdown and Neorg to RichText HTML converter
└── SettingsView.qml      # Settings screen and built-in hotkey cheat sheet
```

---

## License

MIT

# GlazeWM & Zebar Custom Configuration

Optimized, high-performance tiling window management setup for Windows 11/10 using **GlazeWM** and **Zebar**.

---

## Key Features & Enhancements

1. **Native DWM Cloaking (`hide_method: "cloak"`)**:
   - Zero-flicker, hardware-accelerated workspace switching.
   - Preserves Electron, Qt, and browser GPU buffers without app freezing or window state loss.
2. **Alt + Tab & Taskbar Workspace Isolation**:
   - Filtered so pressing `Alt + Tab` only reveals windows on the currently active workspace.
3. **Categorized 3-Tier Window Rules**:
   - **Ignore**: Taskbars, system trays, desktop workers, screen capture overlays (Lightshot, Snipping Tool), GPU overlays.
   - **Floating (with Natural Cascading)**: Terminals (`pwsh`, `WindowsTerminal`, `cmd`), FilePilot (`FPilot`), file pickers (`#32770`), Windows Settings, Task Manager, Control Panel, dialogs, quick utilities (Everything, QuickLook, Bitwarden, KeePassXC).
   - **Tiling**: IDEs & Editors (VS Code, Cursor, Antigravity, JetBrains, Obsidian), browsers (Brave, Chrome, Edge, Firefox), and main messengers.
4. **Auto-Hiding Zebar Top Bar (2-Second Hover)**:
   - Zebar remains hidden off-screen while you work, maximizing vertical screen real estate with a uniform `12px` top gap.
   - Hovering your mouse at the top of the monitor for 2 seconds smoothly slides Zebar down as an interactive overlay; moving the mouse away instantly hides it.
5. **Silent Zebar Integration**:
   - Zero console popups or log windows on reload via native background script (`Restart-Zebar.vbs`).
6. **Elevated Privilege Support**:
   - Complete bypass of Windows UIPI to manage Administrator windows (Task Manager, Admin Terminal) via Windows Task Scheduler.

---

## Keybindings Quick Reference

### Navigation & Focus
- `Alt + H` / `Alt + Left`: Focus Left
- `Alt + L` / `Alt + Right`: Focus Right
- `Alt + K` / `Alt + Up`: Focus Up
- `Alt + J` / `Alt + Down`: Focus Down
- `Alt + Space`: Cycle focus between tiling, floating, and fullscreen windows

### Window Movement
- `Alt + Shift + H` / `Alt + Shift + Left`: Move window Left
- `Alt + Shift + L` / `Alt + Shift + Right`: Move window Right
- `Alt + Shift + K` / `Alt + Shift + Up`: Move window Up
- `Alt + Shift + J` / `Alt + Shift + Down`: Move window Down

### Workspaces (1–9)
- `Alt + 1..9`: Focus Workspace 1 through 9
- `Alt + Shift + 1..9`: Move focused window to Workspace 1 through 9 & switch focus
- `Alt + S`: Switch to recently active workspace
- `Alt + Shift + U` / `Alt + Shift + O`: Move workspace to left / right monitor

### Layout & Window States
- `Alt + V`: Toggle tiling direction (horizontal / vertical)
- `Alt + T`: Force focused window to tiling mode
- `Alt + Shift + Space`: Toggle floating mode (centered)
- `Alt + F`: Toggle fullscreen mode
- `Alt + M`: Minimize window
- `Alt + \``: Close focused window

### Window Resizing
- `Alt + [` / `Alt + ]`: Resize width (-2% / +2%)
- `Alt + ;` / `Alt + '`: Resize height (-2% / +2%)
- `Alt + R`: Enter interactive resize mode (`HJKL` or `Arrow Keys` to resize, `Escape` or `Enter` to exit)

### System & Window Manager Controls
- `Alt + /`: Open PowerShell Terminal
- `Alt + Shift + R`: Reload GlazeWM configuration & silently restart Zebar
- `Alt + Shift + W`: Redraw all windows
- `Alt + Shift + P`: Pause / Resume GlazeWM (ideal for gaming or screen sharing)
- `Alt + Shift + E`: Safe exit GlazeWM
- `Ctrl + Delete`: Quick PC Boost (memory trim + temp clean)
- `Ctrl + Insert`: Safe Storage Cleanup GUI

---

## Utility Scripts

### 1. `Inspect-GlazeWindow.ps1` (Diagnostic & Rule Generator)
Diagnoses any window and outputs ready-to-paste YAML rules for `config.yaml`:
```powershell
# Inspect the active focused window (gives 2 seconds to focus the target window)
pwsh -NoProfile -File "$HOME\.glzr\Inspect-GlazeWindow.ps1"

# List all windows currently managed by GlazeWM
pwsh -NoProfile -File "$HOME\.glzr\Inspect-GlazeWindow.ps1" -All
```

### 2. `Register-GlazeWM-AdminTask.ps1` (Admin Privilege Setup)
Registers GlazeWM to start with Administrator privileges at logon without UAC prompts:
```powershell
pwsh -NoProfile -File "$HOME\.glzr\Register-GlazeWM-AdminTask.ps1"
```

### 3. `Restart-Zebar.vbs` (Silent Restarter)
Executed automatically by GlazeWM during config reload to restart Zebar silently in the background with zero terminal popups.

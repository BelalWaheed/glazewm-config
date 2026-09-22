# GlazeWM & Zebar Dotfiles

[![GlazeWM](https://img.shields.io/badge/GlazeWM-v3.10+-0078D4.svg?style=flat-square)](https://github.com/glzr-io/glazewm)
[![Zebar](https://img.shields.io/badge/Zebar-v3.3+-7A1EA1.svg?style=flat-square)](https://github.com/glzr-io/zebar)
[![Platform](https://img.shields.io/badge/Platform-Windows%2011%20%7C%2010-0078D6.svg?style=flat-square)](https://www.microsoft.com/windows)
[![PowerShell](https://img.shields.io/badge/PowerShell-v7.0+-5391FE.svg?style=flat-square)](https://github.com/PowerShell/PowerShell)
[![CI](https://img.shields.io/badge/CI-Automated-2EA44F.svg?style=flat-square)](.github/workflows/ci.yml)
[![License](https://img.shields.io/badge/License-MIT-28A745.svg?style=flat-square)](LICENSE)

GlazeWM Dotfiles is an open-source tiling window manager configuration and automation suite built with GlazeWM, Zebar, and PowerShell 7 for Windows power users and developers. It solves desktop window clutter and compositor stutter by delivering hardware-accelerated DWM cloaking, automated UIPI privilege elevation, and zero-overhead native system maintenance.

---

## Technical Highlights

- **Hardware DWM Cloaking (`hide_method: "cloak"`)**: Eliminates visual stutter, unmapping lag, and viewport white flashes by delegating window visibility to the Desktop Window Manager compositor attribute (`DWMWA_CLOAK`). Electron, Chromium, and Direct3D swapchains remain buffered in GPU memory across workspace transitions.
- **Alt + Tab Workspace Isolation**: Strict virtual desktop filtering confines native Windows Alt+Tab thumbnails exclusively to windows present on the currently active workspace.
- **Automated UIPI Privilege Bypass**: Generates an interactive Windows Scheduled Task running at `RunLevel: Highest` on user logon, granting GlazeWM uninterrupted control over elevated administrative tools (Task Manager, Admin Terminal, Regedit) without disabling UAC.
- **Zero-WebView2 Native Maintenance**: Embedded PowerShell maintenance utilities utilize native WinForms with Per-Monitor V2 DPI awareness and Win32 `psapi.dll!EmptyWorkingSet`, bypassing heavy Chromium/WebView2 renderer overhead.
- **Silent Subsystem Bridge**: Custom VBScript bridges running under `IMAGE_SUBSYSTEM_WINDOWS_GUI` ensure zero console window flashes (`conhost.exe`) when triggering background scripts, reloads, or PC maintenance.
- **Comprehensive Window Categorization**: Multi-tier rule pipeline distinguishing background system overlays (Lightshot, Snipping Tool, GPU overlays), modal dialogs (`#32770`), centered utilities, floating terminals, and tiled IDEs/browsers.

---

## System Architecture

```mermaid
flowchart TD
    subgraph Windows Kernel & Subsystems
        DWM["Desktop Window Manager (DWM)"]
        UIPI["User Interface Privilege Isolation (UIPI)"]
        TaskSched["Windows Task Scheduler (RunLevel: Highest)"]
    end

    subgraph GlazeWM Core Engine
        GW["glazewm.exe (Tiling Window Manager)"]
        Rules["Window Rule Engine (Ignore / Float / Tile)"]
        CloakEngine["DWM Cloaking Engine (DWMWA_CLOAK)"]
    end

    subgraph UI & System Monitoring
        Zebar["zebar.exe (Status Bar & Widgets)"]
        VBSBridge["Restart-Zebar.vbs (Silent Bridge)"]
    end

    subgraph Native Automation & Maintenance
        Boost["Boost-PC.ps1 (EmptyWorkingSet & Temp)"]
        Clean["Clean-Storage.ps1 (High-DPI WinForms UI)"]
        Inspect["Inspect-GlazeWindow.ps1 (Win32 Diagnostic)"]
    end

    TaskSched -->|Auto-Start at Logon with Admin Token| GW
    GW -->|Bypasses UIPI to Manage Admin Windows| UIPI
    GW -->|Instant Hardware Virtual Desktops| CloakEngine
    CloakEngine -->|DirectComposition Buffer Retention| DWM
    GW -->|Evaluates Window Classes & Processes| Rules
    GW -->|On Config Reload: Alt + Shift + R| VBSBridge
    VBSBridge -->|Subsystem Zero-Console Restart| Zebar
    GW -->|Hotkey Trigger: Ctrl + Delete| Boost
    GW -->|Hotkey Trigger: Ctrl + Insert| Clean
    Inspect -->|Queries Win32 HWND + IPC State| GW
```

---

## Directory Layout

```
.glzr/
├── glazewm/
│   └── config.yaml               # Core GlazeWM configuration, gaps, rules, and keybindings
├── zebar/
│   ├── settings.json             # Zebar status bar settings
│   └── packs/                    # Zebar widget packs (Overline Zebar)
├── docs/
│   ├── README.md                 # Detailed documentation and runbooks
│   └── architecture.md           # Architecture flowcharts and DWM pipeline mechanics
├── .github/
│   └── workflows/
│       └── ci.yml                # CI syntax validation and PSScriptAnalyzer linting
├── Boost-PC.ps1                  # Working-set memory trimmer and temp cleaner
├── Clean-Storage.ps1             # Multi-tier storage cleanup utility with WinForms GUI
├── Inspect-GlazeWindow.ps1       # Real-time Win32 HWND inspector & YAML rule generator
├── Install.ps1                   # 1-Click setup, dependency installer, and verifier
├── Uninstall.ps1                 # Clean teardown, process terminator, and backup utility
├── Register-GlazeWM-AdminTask.ps1# Task Scheduler UIPI elevation configuration
├── Restart-Zebar.vbs             # Silent background restarter for Zebar
├── Run-Boost.vbs                 # Silent background launcher for Boost-PC.ps1
├── Run-CleanStorage.vbs          # Silent background launcher for Clean-Storage.ps1
├── llms.txt                      # AI & LLM discoverability and architectural specification
├── .gitignore                    # Version control ignore rules (preserves logs/.gitkeep)
└── README.md
```

---

## 1-Click Installation & Setup

### Prerequisites
- Windows 10 (Build 19041+) or Windows 11
- PowerShell 7+ (`pwsh.exe`)
- `winget` (Windows Package Manager, included in Windows 10/11)

### Quick Start

1. Clone this repository directly into your user profile directory:
   ```powershell
   git clone https://github.com/<your-username>/glazewm-config.git "$HOME\.glzr"
   ```

2. Run the automated setup script:
   ```powershell
   # Dry-run check (simulates all steps without changing your system):
   pwsh -NoProfile -File "$HOME\.glzr\Install.ps1" -WhatIf

   # Full automated setup with UIPI elevation:
   pwsh -NoProfile -File "$HOME\.glzr\Install.ps1" -RegisterAdminTask
   ```

3. Reload GlazeWM configuration:
   Press `Alt + Shift + R`.

---

## Keybindings Cheatsheet

### Window Navigation & Focus

| Keybinding | Action | Description |
| :--- | :--- | :--- |
| `Alt + H` / `Alt + Left` | `focus --direction left` | Move focus to adjacent window on the left |
| `Alt + L` / `Alt + Right` | `focus --direction right` | Move focus to adjacent window on the right |
| `Alt + K` / `Alt + PageUp` | `focus --direction up` | Move focus to adjacent window above |
| `Alt + J` / `Alt + PageDown` | `focus --direction down` | Move focus to adjacent window below |
| `Alt + Space` | `wm-cycle-focus` | Cycle focus between tiling, floating, and fullscreen windows |

### Window Management & Sizing

| Keybinding | Action | Description |
| :--- | :--- | :--- |
| `Alt + Shift + H` / `Alt + Shift + Left` | `move --direction left` | Move window position to the left |
| `Alt + Shift + L` / `Alt + Shift + Right` | `move --direction right` | Move window position to the right |
| `Alt + Shift + K` / `Alt + Shift + PageUp` | `move --direction up` | Move window position upward |
| `Alt + Shift + J` / `Alt + Shift + PageDown` | `move --direction down` | Move window position downward |
| `Alt + V` | `toggle-tiling-direction` | Toggle split direction between horizontal and vertical |
| `Alt + Shift + Space` | `toggle-floating --centered` | Toggle floating state (centered on screen) |
| `Alt + T` | `toggle-tiling` | Force focused window into tiling tree |
| `Alt + F` | `toggle-fullscreen --maximized` | Toggle window fullscreen state |
| `Alt + M` | `toggle-minimized` | Minimize active window |
| `Alt + \`` | `close` | Gracefully close active window |
| `Alt + [` / `Alt + ]` | `resize --width -2% / +2%` | Adjust window width |
| `Alt + ;` / `Alt + '` | `resize --height -2% / +2%` | Adjust window height |
| `Alt + R` | `wm-enable-binding-mode resize` | Enter interactive resize mode (`HJKL`/Arrows, `Esc`/`Enter` to exit) |

### Workspaces & Displays

| Keybinding | Action | Description |
| :--- | :--- | :--- |
| `Alt + 1..9` | `focus --workspace 1..9` | Switch active view to designated workspace |
| `Alt + Shift + 1..9` | `move --workspace 1..9` | Move focused window to workspace and switch focus |
| `Alt + S` | `focus --recent-workspace` | Jump back to the previously active workspace |
| `Alt + Shift + U` | `move-workspace --direction left` | Move current workspace to left monitor |
| `Alt + Shift + O` | `move-workspace --direction right` | Move current workspace to right monitor |

### System & Maintenance

| Keybinding | Action | Description |
| :--- | :--- | :--- |
| `Alt + /` | `shell-exec wt.exe` | Launch Windows Terminal |
| `Alt + Shift + R` | `wm-reload-config` | Reload GlazeWM configuration and restart Zebar |
| `Alt + Shift + W` | `wm-redraw` | Force redraw all windows to eliminate visual artifacts |
| `Alt + Shift + P` | `wm-toggle-pause` | Pause or resume GlazeWM tiling (for games / presentations) |
| `Alt + Shift + E` | `wm-exit` | Cleanly exit GlazeWM |
| `Ctrl + Delete` | Silent PC Boost | Trim process working sets via `psapi.dll` and clean temporary files |
| `Ctrl + Insert` | Storage Cleanup | Launch native high-DPI WinForms storage reclamation GUI |

---

## Native Maintenance Utilities

### 1. Silent PC Boost (`Ctrl + Delete`)
- **Engine**: [`Boost-PC.ps1`](Boost-PC.ps1) invoked silently via [`Run-Boost.vbs`](Run-Boost.vbs).
- **Mechanism**:
  - Interrogates processes in current user session with working set exceeding 100 MB (excluding critical Windows OS processes).
  - Invokes Win32 API `psapi.dll!EmptyWorkingSet` to flush paging allocations back to disk.
  - Clears `$env:TEMP` directory tree safely while skipping locked handles.
  - Displays a 3-second non-intrusive Windows system tray notification reporting memory freed and temporary files deleted.
  - Records a rolling 50-entry log in `logs/boost.log`.

### 2. High-DPI Storage Cleanup (`Ctrl + Insert`)
- **Engine**: [`Clean-Storage.ps1`](Clean-Storage.ps1) invoked silently via [`Run-CleanStorage.vbs`](Run-CleanStorage.vbs).
- **Mechanism**:
  - Modern WinForms checklist dialog styled with developer dark tokens.
  - Per-Monitor V2 DPI awareness enabled via `SetProcessDpiAwarenessContext(-4)` to guarantee pixel-sharp typography on 4K / high-scaling displays.
  - Three distinct maintenance tiers:
    - **Safe**: User Temp, System Temp, NVIDIA Shader Cache, DirectX Shader Cache, Windows Thumbnail Cache, Crash Dumps, Windows Error Reports.
    - **Developer**: npm cache verification/prune, pnpm store pruning, Chrome/Edge browser cache.
    - **Aggressive**: Steam HTML cache, Component Cleanup (`StartComponentCleanup`), Recycle Bin.
  - Live disk space calculation displaying estimated reclaimable bytes in real time.
  - Records execution metrics in `logs/cleanup.log`.

### 3. Window Inspector & Rule Generator
- **Engine**: [`Inspect-GlazeWindow.ps1`](Inspect-GlazeWindow.ps1).
- **Usage**:
  ```powershell
  # Interactive mode: provides 2 seconds to focus the target window
  pwsh -NoProfile -File "$HOME\.glzr\Inspect-GlazeWindow.ps1"

  # Diagnostic mode: dumps all windows currently managed by GlazeWM
  pwsh -NoProfile -File "$HOME\.glzr\Inspect-GlazeWindow.ps1" -All
  ```
- **Output**: Win32 HWND, Process Name, Window Class Name, Window Title, and pre-formatted YAML rule snippets ready for pasting into `config.yaml`.

---

## Technical FAQ

### Why does GlazeWM fail to focus or move Task Manager or elevated Command Prompts?
Windows User Interface Privilege Isolation (UIPI) prevents standard-integrity processes from sending Win32 window messages or registering event hooks on higher-integrity processes. By default, applications running as Administrator cannot be managed by a standard-user window manager. Running `Register-GlazeWM-AdminTask.ps1` configures GlazeWM to start at user logon with `RunLevel: Highest`, resolving UIPI barriers without triggering UAC elevation prompts during daily operation.

### What is the difference between `cloak` and `hide` methods?
Legacy window management tools use Win32 `ShowWindow(SW_HIDE)` or move inactive windows to virtual coordinates far off-screen (`-32000, -32000`). This causes visible flickering, layout recalculation thrashing, and crashes in GPU-accelerated applications (e.g., Discord, VS Code, Google Chrome) when DirectX swapchains are invalidated. The `cloak` method leverages modern Desktop Window Manager APIs (`DwmSetWindowAttribute(hWnd, DWMWA_CLOAK, ...)`), instructing the compositor to keep all GPU surfaces mapped in video memory while rendering the window invisible, yielding instant transitions.

### Why use VBScript wrappers (`Run-Boost.vbs`) instead of direct PowerShell commands?
When GlazeWM executes a `shell-exec` command calling `powershell.exe` or `pwsh.exe`, the Windows console subsystem allocates a brief console window (`conhost.exe`), resulting in a noticeable black flicker on screen. VBScript scripts executed via `wscript.exe //B` execute within the Windows GUI subsystem (`IMAGE_SUBSYSTEM_WINDOWS_GUI`), completely eliminating terminal allocation artifacts.

---

## Clean Uninstallation

To remove GlazeWM dotfiles and revert Windows to default window management:

```powershell
# Dry run:
pwsh -NoProfile -File "$HOME\.glzr\Uninstall.ps1" -WhatIf

# Full uninstallation with zip backup:
pwsh -NoProfile -File "$HOME\.glzr\Uninstall.ps1" -Backup
```

---

## License

This configuration is open source and licensed under the [MIT License](LICENSE).

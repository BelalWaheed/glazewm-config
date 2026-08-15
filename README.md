# GlazeWM & Zebar Dotfiles

[![GlazeWM](https://img.shields.io/badge/GlazeWM-v3.10+-blue.svg)](https://github.com/glzr-io/glazewm)
[![Zebar](https://img.shields.io/badge/Zebar-v3+-purple.svg)](https://github.com/glzr-io/zebar)
[![Platform](https://img.shields.io/badge/Platform-Windows%2011%20%7C%2010-0078D6.svg)](https://www.microsoft.com/windows)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

An optimized, production-grade tiling window management configuration for Windows 11 and 10 using **GlazeWM** and **Zebar**.

---

## Highlights

- **Hardware DWM Cloaking (`hide_method: "cloak"`)**: Eliminates visual stutter, white flashes, and rendering loss during workspace transitions.
- **Alt + Tab Workspace Isolation**: Windows Virtual Desktop filtering isolates Alt+Tab thumbnails strictly to the active workspace.
- **3-Tier Window Rules**: Categorized handling for background overlays, dialogs (`#32770`), utilities, code editors, and browsers.
- **Screen Capture Compatibility**: Seamless full-screen overlay passthrough for **Lightshot**, **Snipping Tool**, and other screen capture utilities.
- **Silent Background Reload**: Native Windows Script Host integration (`Restart-Zebar.vbs`) for 100% silent Zebar restarts without terminal popups.
- **Admin Privilege Escalation Script**: Automated Scheduled Task generator to bypass Windows UIPI restrictions on elevated windows.
- **Diagnostic Helper Tool**: Interactive PowerShell diagnostic tool (`Inspect-GlazeWindow.ps1`) for inspecting window HWNDs and generating rules.

---

## Directory Structure

```
.glzr/
├── glazewm/
│   └── config.yaml          # Main GlazeWM configuration & keybindings
├── zebar/
│   ├── settings.json        # Zebar widget pack configuration
│   └── .marketplace/        # Installed marketplace packs
├── docs/
│   ├── README.md            # Detailed documentation & cheatsheet
│   └── architecture.md      # Technical architecture & DWM pipeline
├── Inspect-GlazeWindow.ps1  # Real-time window inspection & YAML rule generator
├── Register-GlazeWM-AdminTask.ps1 # Task Scheduler elevation script
├── Restart-Zebar.vbs        # Silent background restarter for Zebar
├── .gitignore               # Ignores runtime log files
└── README.md
```

---

## Quick Start / Installation

1. Clone or copy these dotfiles into your user profile directory:
   ```powershell
   git clone https://github.com/<your-username>/glazewm-config.git "$HOME\.glzr"
   ```
2. Enable Administrator Privileges (bypasses Windows UIPI):
   ```powershell
   pwsh -NoProfile -File "$HOME\.glzr\Register-GlazeWM-AdminTask.ps1"
   ```
3. Reload GlazeWM configuration:
   Press `Alt + Shift + R`.

---

## Keybindings Reference

| Shortcut | Action |
| :--- | :--- |
| `Alt + H / J / K / L` or `Alt + Arrows` | Focus Left / Down / Up / Right |
| `Alt + Shift + H / J / K / L` or `Alt + Shift + Arrows` | Move Window Left / Down / Up / Right |
| `Alt + 1..9` | Focus Workspace 1 through 9 |
| `Alt + Shift + 1..9` | Move window to Workspace 1..9 & follow focus |
| `Alt + S` | Switch to recent workspace |
| `Alt + V` | Toggle tiling split direction (horizontal / vertical) |
| `Alt + T` | Force window into tiling mode |
| `Alt + Shift + Space` | Toggle floating mode (centered) |
| `Alt + F` | Toggle fullscreen mode |
| `Alt + M` | Toggle minimize |
| `Alt + Shift + Q` | Close focused window |
| `Alt + R` | Interactive resize mode (`HJKL` / `Arrows`, `Esc` to exit) |
| `Alt + /` | Open PowerShell terminal |
| `Alt + Shift + R` | Silently reload config & restart Zebar |
| `Alt + Shift + P` | Pause / Resume GlazeWM management |
| `Alt + Shift + E` | Exit GlazeWM |

---

## Documentation

Full architectural documentation and runbooks are available in the [`docs/`](docs/README.md) directory and synced with your Obsidian knowledge vault.

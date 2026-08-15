# GlazeWM & Zebar System Architecture

## Architecture Overview

```mermaid
flowchart TD
    subgraph Windows OS
        DWM[Desktop Window Manager DWM]
        UIPI[User Interface Privilege Isolation]
        TaskSched[Task Scheduler (RunLevel: Highest)]
    end

    subgraph GlazeWM Layer
        GW[glazewm.exe]
        Rules[3-Tier Window Rules: Ignore / Float / Tile]
        Cloak[DWM Cloaking Engine]
    end

    subgraph User Experience
        Zebar[zebar.exe (Status Bar)]
        VBS[Restart-Zebar.vbs (Silent Background Restarter)]
        Diag[Inspect-GlazeWindow.ps1 (Diagnostic Tool)]
    end

    TaskSched -->|Auto-start at Logon with Admin Rights| GW
    GW -->|Bypasses UIPI to Control Admin Windows| UIPI
    GW -->|Instant Hardware-Accelerated Virtual Desktops| Cloak
    Cloak -->|Native Cloak Attribute| DWM
    GW -->|Categorizes App Windows| Rules
    GW -->|On Config Reload (Alt+Shift+R)| VBS
    VBS -->|Zero Console Allocation Restart| Zebar
    Diag -->|Queries Win32 HWND + GlazeWM State| GW
```

---

## Core Architectural Concepts

### 1. DWM Cloaking vs. Legacy Hide
- **Legacy `hide`**: Uses Win32 `ShowWindow(SW_HIDE)` and moves windows off-screen. Causes screen flashing, thread race conditions, and Electron/Chromium/Qt apps losing their DirectX/OpenGL GPU swapchains.
- **Modern `cloak`**: Invokes `DwmSetWindowAttribute(hWnd, DWMWA_CLOAK, ...)`. Windows DWM keeps the window alive and hardware-buffered while making it completely invisible to the compositor. Switching workspaces is instantaneous ($<10\text{ms}$).

### 2. Privilege Escalation & UIPI Isolation
- Windows User Interface Privilege Isolation (UIPI) forbids lower-integrity processes from sending Win32 window messages, hooks (`SetWinEventHook`), or sizing commands (`SetWindowPos`) to higher-integrity (Administrator) processes.
- Running GlazeWM via Windows Task Scheduler with `RunLevel: Highest` elevates the window manager to the highest integrity level, giving it universal control over Task Manager, elevated terminals, and development tools without annoying UAC prompts.

### 3. Rule Matching Pipeline
Rules in [`config.yaml`](file:///c:/Users/bel/.glzr/glazewm/config.yaml) are evaluated sequentially:
1. **Tier 1 (Ignore)**: System trays, overlays (Lightshot, Snipping Tool), GPU overlays. Prevents unintended window slot allocation.
2. **Tier 2 (Float)**: Dialogs (`#32770`), settings, utilities. Keeps small utility windows movable and centered.
3. **Tier 3 (Tile)**: Primary workhorse apps (Browsers, Editors, Terminals, Messengers).
4. **Fallback Default**: Any unclassified window falls back to `initial_state: "tiling"`.

### 4. Zero-Console Background Execution
- Executing console executables (`powershell.exe`, `pwsh.exe`, `cmd.exe`) via `shell-exec` triggers temporary Win32 console allocations that briefly flash or stay visible.
- Using `wscript.exe //B` with [`Restart-Zebar.vbs`](file:///c:/Users/bel/.glzr/Restart-Zebar.vbs) ensures that the process runs entirely within the Windows GUI subsystem (`IMAGE_SUBSYSTEM_WINDOWS_GUI`), guaranteeing zero console windows or log popups.

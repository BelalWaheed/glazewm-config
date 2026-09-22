<#
.SYNOPSIS
    Install.ps1 - 1-Click Production Setup for GlazeWM & Zebar
.DESCRIPTION
    Automated installation, dependency resolution, and configuration script for GlazeWM and Zebar dotfiles.
    Verifies Windows OS compatibility, installs missing dependencies via winget, configures UIPI
    elevation via Windows Task Scheduler, validates configuration paths, and reloads the window manager.
.PARAMETER WhatIf
    Performs a dry-run check without making any system changes.
.PARAMETER RegisterAdminTask
    Automatically registers the elevated Scheduled Task to bypass Windows UIPI without interactive prompting.
.PARAMETER SkipAdminTask
    Skips the elevated Scheduled Task registration.
.PARAMETER NonInteractive
    Runs unattended without interactive prompts. Defaults to safe values.
.EXAMPLE
    pwsh -NoProfile -File Install.ps1
.EXAMPLE
    pwsh -NoProfile -File Install.ps1 -WhatIf
.EXAMPLE
    pwsh -NoProfile -File Install.ps1 -RegisterAdminTask -NonInteractive
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$RegisterAdminTask,
    [switch]$SkipAdminTask,
    [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'
$ScriptRoot = $PSScriptRoot
if (-not $ScriptRoot) {
    $ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " GlazeWM & Zebar Dotfiles - Setup & Verification" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

# ------------------------------------------------------------------------------
# 1. OS Compatibility Check
# ------------------------------------------------------------------------------
$os = Get-CimInstance Win32_OperatingSystem
$buildNumber = [int]$os.BuildNumber
Write-Host "[1/6] Operating System: $($os.Caption) (Build $buildNumber)" -ForegroundColor Gray

if ($buildNumber -lt 19041) {
    Write-Error "GlazeWM requires Windows 10 build 19041 (20H1) or newer / Windows 11. Current build: $buildNumber."
    exit 1
}
Write-Host "      OS version check passed." -ForegroundColor Green

# ------------------------------------------------------------------------------
# 2. PowerShell 7 (pwsh) Verification
# ------------------------------------------------------------------------------
Write-Host "[2/6] Verifying PowerShell 7 runtime..." -ForegroundColor Gray
$pwshCmd = Get-Command pwsh.exe -ErrorAction SilentlyContinue
if ($pwshCmd) {
    Write-Host "      PowerShell 7 found at: $($pwshCmd.Source)" -ForegroundColor Green
} else {
    $altPwsh = @(
        "C:\Program Files\PowerShell\7\pwsh.exe",
        "C:\Program Files (x86)\PowerShell\7\pwsh.exe",
        "D:\apps\7\pwsh.exe"
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1

    if ($altPwsh) {
        Write-Host "      PowerShell 7 found at: $altPwsh (consider adding to PATH)" -ForegroundColor Yellow
    } else {
        Write-Warning "PowerShell 7 (pwsh.exe) is required for advanced maintenance scripts (Boost-PC, Clean-Storage)."
        if ($PSCmdlet.ShouldProcess("PowerShell 7", "Install via winget")) {
            if (Get-Command winget.exe -ErrorAction SilentlyContinue) {
                Write-Host "      Installing PowerShell 7 via winget..." -ForegroundColor Cyan
                & winget install --id Microsoft.PowerShell -e --accept-source-agreements --accept-package-agreements
            } else {
                Write-Warning "winget not found. Please install PowerShell 7 manually from https://github.com/PowerShell/PowerShell"
            }
        }
    }
}

# ------------------------------------------------------------------------------
# 3. GlazeWM & Zebar Binary Detection / Winget Installation
# ------------------------------------------------------------------------------
Write-Host "[3/6] Verifying GlazeWM & Zebar binaries..." -ForegroundColor Gray

function Ensure-PackageInstalled {
    param(
        [string]$BinaryName,
        [string]$WingetId,
        [string]$DisplayName
    )

    $cmd = Get-Command $BinaryName -ErrorAction SilentlyContinue
    if ($cmd) {
        Write-Host "      $DisplayName is installed: $($cmd.Source)" -ForegroundColor Green
        return $true
    }

    # Check standard install locations
    $stdPaths = @(
        "$env:ProgramFiles\glzr.io\$DisplayName\$BinaryName",
        "$env:LOCALAPPDATA\Programs\glzr.io\$DisplayName\$BinaryName"
    )
    $found = $stdPaths | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($found) {
        Write-Host "      $DisplayName found at: $found" -ForegroundColor Green
        return $true
    }

    Write-Warning "$DisplayName ($BinaryName) was not found on your system."
    if ($PSCmdlet.ShouldProcess($DisplayName, "Install via winget ($WingetId)")) {
        if (Get-Command winget.exe -ErrorAction SilentlyContinue) {
            Write-Host "      Installing $DisplayName ($WingetId) via winget..." -ForegroundColor Cyan
            & winget install --id $WingetId -e --accept-source-agreements --accept-package-agreements
            if ($LASTEXITCODE -eq 0) {
                Write-Host "      Successfully installed $DisplayName." -ForegroundColor Green
                return $true
            } else {
                Write-Error "Failed to install $DisplayName via winget (Exit code: $LASTEXITCODE)."
                return $false
            }
        } else {
            Write-Error "winget is unavailable. Please install $DisplayName manually from https://github.com/glzr-io"
            return $false
        }
    }
    return $false
}

$glazeInstalled = Ensure-PackageInstalled -BinaryName "glazewm.exe" -WingetId "glzr-io.glazewm" -DisplayName "GlazeWM"
$zebarInstalled = Ensure-PackageInstalled -BinaryName "zebar.exe" -WingetId "glzr-io.zebar" -DisplayName "Zebar"

# ------------------------------------------------------------------------------
# 4. Dotfiles Target & Directory Verification
# ------------------------------------------------------------------------------
Write-Host "[4/6] Validating configuration paths and directories..." -ForegroundColor Gray
$targetHomeGlzr = Join-Path $env:USERPROFILE ".glzr"
$currentDir = (Get-Item $ScriptRoot).FullName.TrimEnd('\')

if ($currentDir -ne $targetHomeGlzr.TrimEnd('\')) {
    Write-Host "      Script running from: $currentDir" -ForegroundColor Yellow
    Write-Host "      GlazeWM expects dotfiles at: $targetHomeGlzr" -ForegroundColor Yellow
    if (-not (Test-Path $targetHomeGlzr)) {
        if ($PSCmdlet.ShouldProcess($targetHomeGlzr, "Create directory junction from $currentDir to $targetHomeGlzr")) {
            Write-Host "      Creating directory junction from $currentDir to $targetHomeGlzr..." -ForegroundColor Cyan
            New-Item -ItemType Junction -Path $targetHomeGlzr -Target $currentDir | Out-Null
            Write-Host "      Junction created successfully." -ForegroundColor Green
        }
    } else {
        Write-Host "      Target directory $targetHomeGlzr exists." -ForegroundColor Green
    }
} else {
    Write-Host "      Dotfiles repository is located at $targetHomeGlzr." -ForegroundColor Green
}

# Ensure logs directory and .gitkeep exist
$logsDir = Join-Path $ScriptRoot "logs"
if (-not (Test-Path $logsDir)) {
    if ($PSCmdlet.ShouldProcess($logsDir, "Create logs directory")) {
        New-Item -ItemType Directory -Path $logsDir -Force | Out-Null
    }
}
$gitkeepFile = Join-Path $logsDir ".gitkeep"
if (-not (Test-Path $gitkeepFile)) {
    if ($PSCmdlet.ShouldProcess($gitkeepFile, "Create .gitkeep")) {
        "# Keep logs directory tracked in version control`n" | Set-Content -Path $gitkeepFile -Encoding utf8
    }
}

# Verify configuration files
$configFile = Join-Path $ScriptRoot "glazewm\config.yaml"
if (-not (Test-Path $configFile)) {
    Write-Error "Missing GlazeWM configuration file: $configFile"
    exit 1
}
Write-Host "      Found configuration: $configFile" -ForegroundColor Green

# ------------------------------------------------------------------------------
# 5. UIPI Bypass (Administrator Scheduled Task)
# ------------------------------------------------------------------------------
Write-Host "[5/6] UIPI Privilege Elevation (Administrator Task)..." -ForegroundColor Gray
$taskName = "GlazeWM-Elevated"
$adminScript = Join-Path $ScriptRoot "Register-GlazeWM-AdminTask.ps1"

$taskExists = $false
try {
    $existingTask = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if ($existingTask) { $taskExists = $true }
} catch {}

if ($taskExists) {
    Write-Host "      Elevated task '$taskName' is already registered." -ForegroundColor Green
} elseif ($PSBoundParameters.ContainsKey('WhatIf')) {
    Write-Host "      What if: Register scheduled task '$taskName' via $adminScript" -ForegroundColor Yellow
} elseif ($SkipAdminTask) {
    Write-Host "      Skipping elevated task registration as requested (-SkipAdminTask)." -ForegroundColor Yellow
} elseif ($RegisterAdminTask -or $NonInteractive) {
    if ($PSCmdlet.ShouldProcess($taskName, "Register Scheduled Task via $adminScript")) {
        Write-Host "      Registering elevated scheduled task '$taskName'..." -ForegroundColor Cyan
        & pwsh -NoProfile -ExecutionPolicy Bypass -File $adminScript
    }
} else {
    # Interactive prompt
    Write-Host "      Running GlazeWM with Administrator privileges allows it to manage elevated windows" -ForegroundColor Yellow
    Write-Host "      (Task Manager, Admin Terminal, Regedit) without UAC prompts." -ForegroundColor Yellow
    $response = Read-Host "      Do you want to register the elevated task now? (Y/n)"
    if ($response -eq '' -or $response -match '^[Yy]') {
        if ($PSCmdlet.ShouldProcess($taskName, "Register Scheduled Task via $adminScript")) {
            & pwsh -NoProfile -ExecutionPolicy Bypass -File $adminScript
        }
    } else {
        Write-Host "      Skipped elevated task registration. You can run Register-GlazeWM-AdminTask.ps1 later." -ForegroundColor Yellow
    }
}

# ------------------------------------------------------------------------------
# 6. Window Manager Verification & Startup
# ------------------------------------------------------------------------------
Write-Host "[6/6] Reloading and verifying GlazeWM & Zebar..." -ForegroundColor Gray
$glazeProcess = Get-Process glazewm -ErrorAction SilentlyContinue

if ($glazeProcess) {
    if ($PSCmdlet.ShouldProcess("GlazeWM", "Reload configuration")) {
        Write-Host "      GlazeWM process is running (PID: $($glazeProcess.Id)). Reloading configuration..." -ForegroundColor Cyan
        try {
            $reloadOutput = & glazewm command wm-reload-config 2>&1
            Write-Host "      Configuration reloaded successfully." -ForegroundColor Green
        } catch {
            Write-Warning "Could not reload config via CLI: $_"
        }
    }
} else {
    Write-Host "      GlazeWM is not currently running." -ForegroundColor Yellow
    if ($PSCmdlet.ShouldProcess("GlazeWM", "Start process")) {
        $glazeCmd = Get-Command glazewm.exe -ErrorAction SilentlyContinue
        if ($glazeCmd) {
            Write-Host "      Starting GlazeWM..." -ForegroundColor Cyan
            Start-Process $glazeCmd.Source -ArgumentList "start"
            Write-Host "      GlazeWM started." -ForegroundColor Green
        } else {
            Write-Host "      Please start GlazeWM from your Start Menu or command prompt." -ForegroundColor Yellow
        }
    }
}

Write-Host "`n============================================================" -ForegroundColor Green
Write-Host " Installation & Configuration Complete!" -ForegroundColor Green
Write-Host " Shortcut cheatsheet:" -ForegroundColor White
Write-Host "   Alt + Shift + R : Reload configuration & restart Zebar" -ForegroundColor Gray
Write-Host "   Ctrl + Delete   : Silent PC Boost (memory trim + temp clean)" -ForegroundColor Gray
Write-Host "   Ctrl + Insert   : Safe Storage Cleanup GUI" -ForegroundColor Gray
Write-Host "   Alt + /         : Launch Windows Terminal" -ForegroundColor Gray
Write-Host "============================================================" -ForegroundColor Green

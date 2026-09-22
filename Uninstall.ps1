<#
.SYNOPSIS
    Uninstall.ps1 - Clean Teardown for GlazeWM & Zebar Setup
.DESCRIPTION
    Safely terminates running instances of GlazeWM and Zebar, removes elevated scheduled tasks,
    cleans up scheduled task registrations, and optionally archives or removes configuration files.
.PARAMETER Backup
    Creates a timestamped zip archive of the configuration directory before removal.
.PARAMETER RemoveConfig
    Removes the configuration directory.
.PARAMETER Force
    Executes teardown without interactive confirmation prompts.
.PARAMETER WhatIf
    Performs a dry run showing actions that would be taken without modifying the system.
.EXAMPLE
    pwsh -NoProfile -File Uninstall.ps1
.EXAMPLE
    pwsh -NoProfile -File Uninstall.ps1 -WhatIf
.EXAMPLE
    pwsh -NoProfile -File Uninstall.ps1 -Backup -RemoveConfig -Force
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$Backup,
    [switch]$RemoveConfig,
    [switch]$Force,
    [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'
$ScriptRoot = $PSScriptRoot
if (-not $ScriptRoot) {
    $ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " GlazeWM & Zebar Dotfiles - Teardown & Cleanup" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

# ------------------------------------------------------------------------------
# 1. Terminate Running Processes
# ------------------------------------------------------------------------------
Write-Host "[1/4] Stopping GlazeWM and Zebar processes..." -ForegroundColor Gray
$processesToStop = @('glazewm', 'zebar')

foreach ($procName in $processesToStop) {
    $procs = Get-Process -Name $procName -ErrorAction SilentlyContinue
    if ($procs) {
        if ($PSCmdlet.ShouldProcess("$procName ($($procs.Count) instance(s))", "Terminate process")) {
            Write-Host "      Terminating $procName..." -ForegroundColor Cyan
            Stop-Process -Name $procName -Force -ErrorAction SilentlyContinue
            Write-Host "      $procName stopped." -ForegroundColor Green
        }
    } else {
        Write-Host "      $procName is not currently running." -ForegroundColor Gray
    }
}

# ------------------------------------------------------------------------------
# 2. Unregister Elevated Scheduled Task
# ------------------------------------------------------------------------------
Write-Host "[2/4] Removing UIPI Scheduled Task..." -ForegroundColor Gray
$taskName = "GlazeWM-Elevated"

$task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($task) {
    if ($PSCmdlet.ShouldProcess($taskName, "Unregister Scheduled Task")) {
        Write-Host "      Unregistering scheduled task '$taskName'..." -ForegroundColor Cyan
        Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
        Write-Host "      Scheduled task '$taskName' removed." -ForegroundColor Green
    }
} else {
    Write-Host "      Scheduled task '$taskName' not found or already unregistered." -ForegroundColor Gray
}

# ------------------------------------------------------------------------------
# 3. Optional Backup of Configuration
# ------------------------------------------------------------------------------
Write-Host "[3/4] Configuration Archive / Backup..." -ForegroundColor Gray
$shouldBackup = $Backup
if ($PSBoundParameters.ContainsKey('WhatIf')) {
    Write-Host "      What if: Backup option evaluation." -ForegroundColor Yellow
} elseif (-not $shouldBackup -and -not $Force -and -not $NonInteractive) {
    $resp = Read-Host "      Do you want to create a backup archive of your dotfiles before proceeding? (Y/n)"
    if ($resp -eq '' -or $resp -match '^[Yy]') {
        $shouldBackup = $true
    }
}

if ($shouldBackup -and -not $PSBoundParameters.ContainsKey('WhatIf')) {
    $timestamp = (Get-Date).ToString("yyyyMMdd-HHmmss")
    $backupZip = Join-Path $env:USERPROFILE "glazewm-backup-$timestamp.zip"
    if ($PSCmdlet.ShouldProcess($backupZip, "Create archive of $ScriptRoot")) {
        Write-Host "      Compressing configuration to: $backupZip..." -ForegroundColor Cyan
        Compress-Archive -Path "$ScriptRoot\*" -DestinationPath $backupZip -CompressionLevel Optimal -Force
        Write-Host "      Backup saved to: $backupZip" -ForegroundColor Green
    }
} else {
    Write-Host "      Skipping backup archive." -ForegroundColor Gray
}

# ------------------------------------------------------------------------------
# 4. Optional Directory Cleanup
# ------------------------------------------------------------------------------
Write-Host "[4/4] Configuration directory removal..." -ForegroundColor Gray
$shouldRemove = $RemoveConfig

if ($PSBoundParameters.ContainsKey('WhatIf')) {
    Write-Host "      What if: Directory removal evaluation." -ForegroundColor Yellow
} elseif (-not $shouldRemove -and -not $Force -and -not $NonInteractive) {
    $resp = Read-Host "      Do you want to permanently delete the configuration folder ($ScriptRoot)? (y/N)"
    if ($resp -match '^[Yy]') {
        $shouldRemove = $true
    }
}

if ($shouldRemove -and -not $PSBoundParameters.ContainsKey('WhatIf')) {
    if ($PSCmdlet.ShouldProcess($ScriptRoot, "Delete directory and all contents")) {
        Write-Host "      Removing $ScriptRoot..." -ForegroundColor Yellow
        Remove-Item -Path $ScriptRoot -Recurse -Force
        Write-Host "      Configuration directory removed." -ForegroundColor Green
    }
} else {
    Write-Host "      Configuration directory retained at: $ScriptRoot" -ForegroundColor Gray
}

Write-Host "`n============================================================" -ForegroundColor Green
Write-Host " Teardown completed successfully." -ForegroundColor Green
Write-Host " Windows Desktop has reverted to default window management." -ForegroundColor White
Write-Host "============================================================" -ForegroundColor Green

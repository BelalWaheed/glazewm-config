<#
.SYNOPSIS
    Register-GlazeWM-AdminTask.ps1 - Elevate GlazeWM via Windows Task Scheduler
.DESCRIPTION
    Creates a Scheduled Task that runs GlazeWM at logon with Administrator
    (Highest) privileges without UAC prompts. This fixes the Windows UIPI
    limitation where GlazeWM cannot control elevated apps (Task Manager, Admin Terminal, etc.).
.EXAMPLE
    pwsh -NoProfile -File C:\Users\bel\.glzr\Register-GlazeWM-AdminTask.ps1
    pwsh -NoProfile -File C:\Users\bel\.glzr\Register-GlazeWM-AdminTask.ps1 -Uninstall
#>

[CmdletBinding()]
param (
    [switch]$Uninstall,
    [switch]$StartNow
)

$TaskName = "GlazeWM-Elevated"
$GlazeExePath = "C:\Program Files\glzr.io\GlazeWM\glazewm.exe"
$RegPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
$RegName = "GlazeWM"

# Verify GlazeWM binary location
if (-not (Test-Path $GlazeExePath)) {
    $found = (Get-Command glazewm.exe -ErrorAction SilentlyContinue).Source
    if ($found -and (Test-Path $found)) {
        $GlazeExePath = $found
    } else {
        Write-Error "Could not find glazewm.exe. Please ensure GlazeWM is installed."
        exit 1
    }
}

if ($Uninstall) {
    Write-Host "Unregistering scheduled task '$TaskName'..." -ForegroundColor Yellow
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "Task removed. You can re-enable standard startup via GlazeWM settings if desired." -ForegroundColor Green
    exit 0
}

# Check for Administrator elevation
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Warning "This script requires Administrator privileges to register an elevated task."
    Write-Host "Relaunching with elevation prompt..." -ForegroundColor Cyan
    Start-Process pwsh -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit 0
}

Write-Host "Configuring GlazeWM to run with Administrator privileges..." -ForegroundColor Cyan

# 1. Remove non-elevated registry run entry to prevent duplicate standard user launch
if (Get-ItemProperty -Path $RegPath -Name $RegName -ErrorAction SilentlyContinue) {
    Remove-ItemProperty -Path $RegPath -Name $RegName -ErrorAction SilentlyContinue
    Write-Host "Removed standard user registry startup entry." -ForegroundColor Green
}

# 2. Define Scheduled Task Components
$action = New-ScheduledTaskAction -Execute $GlazeExePath -Argument "start"
$trigger = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -RunLevel Highest -LogonType Interactive
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit 0 -Priority 4

# 3. Register / Overwrite Scheduled Task
Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force | Out-Null
Write-Host "Successfully registered scheduled task: '$TaskName' (RunLevel: Highest)." -ForegroundColor Green
Write-Host "GlazeWM will now start with Administrator privileges at logon, allowing full control over all apps." -ForegroundColor Cyan

if ($StartNow) {
    Write-Host "Starting GlazeWM via Task Scheduler..." -ForegroundColor Cyan
    Start-ScheduledTask -TaskName $TaskName
}

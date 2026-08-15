<#
.SYNOPSIS
    Inspect-GlazeWindow.ps1 - GlazeWM Window Diagnostic & Rule Generator
.DESCRIPTION
    Inspects the currently active foreground window or lists all windows detected
    by GlazeWM, displaying Process Name, Class Name, Title, and HWND, and generating
    ready-to-use GlazeWM YAML window_rules configuration snippets.
.EXAMPLE
    pwsh -NoProfile -File C:\Users\bel\.glzr\Inspect-GlazeWindow.ps1
    pwsh -NoProfile -File C:\Users\bel\.glzr\Inspect-GlazeWindow.ps1 -All
#>

[CmdletBinding()]
param (
    [switch]$All,
    [int]$DelaySeconds = 2
)

# Load Win32 API signatures for foreground window inspection
$Win32TypeDef = @"
using System;
using System.Text;
using System.Runtime.InteropServices;

public class Win32Window {
    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Auto)]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Auto)]
    public static extern int GetClassName(IntPtr hWnd, StringBuilder lpClassName, int nMaxCount);

    [DllImport("user32.dll", SetLastError = true)]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
}
"@

if (-not ([System.Management.Automation.PSTypeName]'Win32Window').Type) {
    Add-Type -TypeDefinition $Win32TypeDef -ErrorAction SilentlyContinue
}

function Get-ForegroundWindowInfo {
    $hwnd = [Win32Window]::GetForegroundWindow()
    if ($hwnd -eq [IntPtr]::Zero) {
        return $null
    }

    $titleBuilder = New-Object System.Text.StringBuilder 512
    [void][Win32Window]::GetWindowText($hwnd, $titleBuilder, 512)
    $title = $titleBuilder.ToString()

    $classBuilder = New-Object System.Text.StringBuilder 256
    [void][Win32Window]::GetClassName($hwnd, $classBuilder, 256)
    $className = $classBuilder.ToString()

    $processId = 0
    [void][Win32Window]::GetWindowThreadProcessId($hwnd, [ref]$processId)
    $process = Get-Process -Id $processId -ErrorAction SilentlyContinue

    return [PSCustomObject]@{
        Hwnd        = $hwnd
        ProcessId   = $processId
        ProcessName = if ($process) { $process.ProcessName } else { "Unknown" }
        ClassName   = $className
        Title       = $title
    }
}

if ($All) {
    Write-Host "`n=== All GlazeWM Managed Windows ===" -ForegroundColor Cyan
    try {
        $rawGlaze = & glazewm query windows 2>$null | ConvertFrom-Json
        if ($rawGlaze -and $rawGlaze.data -and $rawGlaze.data.windows) {
            $windows = $rawGlaze.data.windows | Select-Object @(
                @{Name="Process"; Expression={$_.processName}},
                @{Name="Class"; Expression={$_.className}},
                @{Name="State"; Expression={$_.state.type}},
                @{Name="Handle"; Expression={$_.handle}},
                @{Name="Title"; Expression={$_.title}}
            )
            $windows | Format-Table -AutoSize
        } else {
            Write-Host "No windows currently managed or GlazeWM is not running." -ForegroundColor Yellow
        }
    } catch {
        Write-Host "Could not query GlazeWM. Is glazewm.exe running?" -ForegroundColor Red
    }
    exit 0
}

Write-Host "`n[GlazeWM Inspector] Focus the target window within $DelaySeconds seconds..." -ForegroundColor Cyan
Start-Sleep -Seconds $DelaySeconds

$info = Get-ForegroundWindowInfo
if (-not $info) {
    Write-Error "Could not detect active foreground window."
    exit 1
}

Write-Host "`n=== Focused Window Inspection Details ===" -ForegroundColor Green
Write-Host ("Process Name:  " + $info.ProcessName) -ForegroundColor Yellow
Write-Host ("Class Name:     " + $info.ClassName)   -ForegroundColor Yellow
Write-Host ("Window Title:   " + $info.Title)       -ForegroundColor Yellow
Write-Host ("Window Handle:  0x{0:X} ({1})" -f $info.Hwnd.ToInt64(), $info.Hwnd.ToInt64()) -ForegroundColor Gray

# Check status against running GlazeWM
try {
    $rawGlaze = & glazewm query windows 2>$null | ConvertFrom-Json
    if ($rawGlaze -and $rawGlaze.data -and $rawGlaze.data.windows) {
        $managed = $rawGlaze.data.windows | Where-Object { $_.handle -eq $info.Hwnd.ToInt64() -or $_.processName -eq $info.ProcessName }
        if ($managed) {
            Write-Host "`nGlazeWM Status: MANAGED (State: $($managed.state.type))" -ForegroundColor Green
        } else {
            Write-Host "`nGlazeWM Status: NOT MANAGED / UNTRACKED" -ForegroundColor Red
        }
    }
} catch {
    # GlazeWM query failed or not active
}

Write-Host "`n=== Suggested Rule Configurations (config.yaml) ===" -ForegroundColor Cyan
Write-Host "# Option A: Force Tiling" -ForegroundColor Gray
Write-Host @"
  - commands: ["set-tiling"]
    match:
      - window_process: { equals: "$($info.ProcessName)" }
"@ -ForegroundColor White

Write-Host "`n# Option B: Force Floating (Centered)" -ForegroundColor Gray
Write-Host @"
  - commands: ["set-floating --centered"]
    match:
      - window_process: { equals: "$($info.ProcessName)" }
"@ -ForegroundColor White

Write-Host "`n# Option C: Ignore / Do Not Tile" -ForegroundColor Gray
Write-Host @"
  - commands: ["ignore"]
    match:
      - window_process: { equals: "$($info.ProcessName)" }
"@ -ForegroundColor White

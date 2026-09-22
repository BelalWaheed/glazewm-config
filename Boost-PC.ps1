#Requires -Version 7

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$psapiDef = @'
[DllImport("psapi.dll", SetLastError = true)]
public static extern bool EmptyWorkingSet(IntPtr hProcess);
'@

if (-not ([System.Management.Automation.PSTypeName]'Win32.Psapi').Type) {
    Add-Type -MemberDefinition $psapiDef -Name 'Psapi' -Namespace 'Win32' -ErrorAction SilentlyContinue
}

# 1. Measure available memory before
$memBeforeKB = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory

# 2. Find target processes in current user session where WorkingSet64 > 100MB
$currentSessionId = [System.Diagnostics.Process]::GetCurrentProcess().SessionId
$excludedProcesses = @(
    'System',
    'Idle',
    'csrss',
    'lsass',
    'services',
    'svchost',
    'dwm',
    'Registry',
    'smss',
    'wininit',
    'winlogon',
    'fontdrvhost',
    'Memory Compression'
)

$targetProcesses = Get-Process | Where-Object {
    $_.SessionId -eq $currentSessionId -and
    $_.WorkingSet64 -gt 100MB -and
    $_.ProcessName -notin $excludedProcesses
}

# 3. Trim working sets using EmptyWorkingSet
$procSuccessCount = 0
$procFailCount = 0
foreach ($proc in $targetProcesses) {
    try {
        if (-not $proc.HasExited) {
            $res = [Win32.Psapi]::EmptyWorkingSet($proc.Handle)
            if ($res) { $procSuccessCount++ } else { $procFailCount++ }
        }
    } catch {
        $procFailCount++
    }
}

# 4. Clean user temp recursively, tracking bytes deleted
$tempBytesDeleted = [long]0
$tempFiles = Get-ChildItem -Path $env:TEMP -Recurse -File -Force -ErrorAction SilentlyContinue
foreach ($file in $tempFiles) {
    try {
        $len = $file.Length
        Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
        $tempBytesDeleted += $len
    } catch {
        # Silently skip locked or in-use files
    }
}

Get-ChildItem -Path $env:TEMP -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object {
    try {
        Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
    } catch {
        # Silently skip non-empty or locked directories
    }
}

# 5. Measure available memory after
$memAfterKB = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory
$diffKB = $memAfterKB - $memBeforeKB
$workingSetsTrimmedMB = [int][math]::Max(0, [math]::Round($diffKB / 1024))
$tempRemovedMB = [int][math]::Round($tempBytesDeleted / 1MB)

# 6. Append to log (keep last 50 entries)
try {
    $logDir = if ($PSScriptRoot) { Join-Path $PSScriptRoot "logs" } else { Join-Path $env:USERPROFILE ".glzr\logs" }
    if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
    $logFile = Join-Path $logDir "boost.log"
    $timestamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    $logEntry = "$timestamp Boost Working sets trimmed: ${workingSetsTrimmedMB} MB TEMP removed: ${tempRemovedMB} MB Processes trimmed: $procSuccessCount Failures: $procFailCount"
    Add-Content -Path $logFile -Value $logEntry -Encoding utf8
    if (Test-Path $logFile) {
        $lines = Get-Content -Path $logFile -ErrorAction SilentlyContinue
        if ($lines.Count -gt 50) {
            $lines | Select-Object -Last 50 | Set-Content -Path $logFile -Encoding utf8
        }
    }
} catch {
    # Logging failure should not break script execution
}

# 7. Show tooltip notification (BalloonTip) for 3 seconds
$notify = New-Object System.Windows.Forms.NotifyIcon
$notify.Icon = [System.Drawing.SystemIcons]::Information
$notify.BalloonTipTitle = "PC Boost"
$notify.BalloonTipText = "Working sets trimmed: $workingSetsTrimmedMB MB`nTemp removed: $tempRemovedMB MB"
$notify.BalloonTipIcon = [System.Windows.Forms.ToolTipIcon]::Info
$notify.Visible = $true
$notify.ShowBalloonTip(3000)

Start-Sleep -Seconds 3
$notify.Visible = $false
$notify.Dispose()

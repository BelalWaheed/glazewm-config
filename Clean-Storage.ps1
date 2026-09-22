#Requires -Version 7

[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Safe', 'Developer', 'Aggressive')]
    [string]$Profile = 'Safe',
    
    [switch]$Gui,
    [switch]$NoGui,
    [switch]$ClearRecycleBin,
    [switch]$ClearBrowserCache,
    [switch]$ClearNpmCache,
    [switch]$PrunePnpm,
    [switch]$SkipNvidia,
    [switch]$SkipShaderCache
)

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Enable Per-Monitor V2 DPI awareness to eliminate blurry bitmap scaling on high-DPI displays
try {
    $dpiHelper = @'
    using System;
    using System.Runtime.InteropServices;
    public class DpiHelper {
        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);
        public static readonly IntPtr DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 = new IntPtr(-4);
        public static void EnableHighDpi() {
            try { SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2); } catch {}
        }
    }
'@
    if (-not ([System.Management.Automation.PSTypeName]'DpiHelper').Type) {
        Add-Type -TypeDefinition $dpiHelper -ErrorAction SilentlyContinue
    }
    [DpiHelper]::EnableHighDpi()
} catch {}

function Format-Size ([long]$Bytes) {
    if ($Bytes -ge 1GB) { return '{0:N2} GB' -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return '{0:N1} MB' -f ($Bytes / 1MB) }
    return '{0:N0} KB' -f ($Bytes / 1KB)
}

function Get-DirSize ([string]$Path) {
    if (-not (Test-Path $Path)) { return [long]0 }
    $sum = (Get-ChildItem $Path -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    if ($null -eq $sum) { return [long]0 }
    return [long]$sum
}

function Clean-TargetPaths ([string[]]$Paths) {
    $freed = [long]0
    foreach ($p in $Paths) {
        if (-not (Test-Path $p)) { continue }
        $items = Get-ChildItem -Path $p -Force -ErrorAction SilentlyContinue
        foreach ($item in $items) {
            if ($item.PSIsContainer) {
                $subFiles = Get-ChildItem -LiteralPath $item.FullName -Recurse -File -Force -ErrorAction SilentlyContinue
                $dirSize = [long]0
                foreach ($sf in $subFiles) { $dirSize += $sf.Length }
                try {
                    Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction Stop
                    $freed += $dirSize
                } catch {
                    foreach ($sf in $subFiles) {
                        try {
                            $flen = $sf.Length
                            Remove-Item -LiteralPath $sf.FullName -Force -ErrorAction Stop
                            $freed += $flen
                        } catch {}
                    }
                }
            } else {
                try {
                    $flen = $item.Length
                    Remove-Item -LiteralPath $item.FullName -Force -ErrorAction Stop
                    $freed += $flen
                } catch {}
            }
        }
    }
    return $freed
}

function Get-RecycleBinSize {
    $total = [long]0
    Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | ForEach-Object {
        $binPath = Join-Path $_.Root '$Recycle.Bin'
        if (Test-Path $binPath) {
            $sum = (Get-ChildItem -LiteralPath $binPath -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
            if ($null -ne $sum) { $total += [long]$sum }
        }
    }
    return $total
}

# ------------------------------------------------------------------------------
# Central Category Definitions
# ------------------------------------------------------------------------------
$nvPaths = @(
    "$env:LOCALAPPDATA\NVIDIA\DXCache\*",
    "$env:LOCALAPPDATA\NVIDIA\GLCache\*",
    "$env:PROGRAMDATA\NVIDIA Corporation\NV_Cache\*"
)

$werPaths = @(
    "$env:PROGRAMDATA\Microsoft\Windows\WER\ReportArchive\*",
    "$env:PROGRAMDATA\Microsoft\Windows\WER\ReportQueue\*"
)

$browserPaths = @(
    "$env:LOCALAPPDATA\Google\Chrome\User Data\*\Cache\Cache_Data\*",
    "$env:LOCALAPPDATA\Microsoft\Edge\User Data\*\Cache\Cache_Data\*"
)

$allDefinitions = @(
    # SAFE
    [PSCustomObject]@{
        Id          = 'UserTemp'
        Name        = 'User Temp'
        Tier        = 'Safe'
        Description = 'Temporary application files'
        Type        = 'Files'
        Paths       = @("$env:TEMP\*")
        Enabled     = $true
    },
    [PSCustomObject]@{
        Id          = 'SystemTemp'
        Name        = 'System Temp'
        Tier        = 'Safe'
        Description = 'Windows system temporary files'
        Type        = 'Files'
        Paths       = @('C:\Windows\Temp\*')
        Enabled     = $true
    },
    [PSCustomObject]@{
        Id          = 'NvidiaCache'
        Name        = 'NVIDIA Cache'
        Tier        = 'Safe'
        Description = 'Regenerated automatically by GPU'
        Type        = 'Files'
        Paths       = $nvPaths
        Enabled     = (-not $SkipNvidia -and -not $SkipShaderCache)
    },
    [PSCustomObject]@{
        Id          = 'D3DShaderCache'
        Name        = 'DirectX Shader Cache'
        Tier        = 'Safe'
        Description = 'Regenerated automatically'
        Type        = 'Files'
        Paths       = @("$env:LOCALAPPDATA\D3DSCache\*")
        Enabled     = (-not $SkipShaderCache)
    },
    [PSCustomObject]@{
        Id          = 'ThumbnailCache'
        Name        = 'Thumbnail Cache'
        Tier        = 'Safe'
        Description = 'Windows recreates thumbnails on demand'
        Type        = 'Files'
        Paths       = @("$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache_*")
        Enabled     = $true
    },
    [PSCustomObject]@{
        Id          = 'CrashDumps'
        Name        = 'Crash Dumps'
        Tier        = 'Safe'
        Description = 'Disposable diagnostic crash dumps'
        Type        = 'Files'
        Paths       = @("$env:LOCALAPPDATA\CrashDumps\*")
        Enabled     = $true
    },
    [PSCustomObject]@{
        Id          = 'WER'
        Name        = 'Windows Error Reports'
        Tier        = 'Safe'
        Description = 'Queued & archived error reports'
        Type        = 'Files'
        Paths       = $werPaths
        Enabled     = $true
    },
    # DEVELOPER
    [PSCustomObject]@{
        Id          = 'NpmCache'
        Name        = 'npm Cache'
        Tier        = 'Developer'
        Description = 'npm cache integrity verify / prune'
        Type        = 'Npm'
        Paths       = @("$env:LOCALAPPDATA\npm-cache")
        Enabled     = ($Profile -in @('Developer', 'Aggressive') -or $ClearNpmCache)
    },
    [PSCustomObject]@{
        Id          = 'PnpmStore'
        Name        = 'pnpm Store'
        Tier        = 'Developer'
        Description = 'Prune unreferenced packages from store'
        Type        = 'Pnpm'
        Paths       = @("$env:LOCALAPPDATA\pnpm\store")
        Enabled     = ($Profile -in @('Developer', 'Aggressive') -or $PrunePnpm)
    },
    [PSCustomObject]@{
        Id          = 'BrowserCache'
        Name        = 'Browser Cache'
        Tier        = 'Developer'
        Description = 'Chrome & Edge caches (browsers must be closed)'
        Type        = 'Browser'
        Paths       = $browserPaths
        Enabled     = ($Profile -in @('Developer', 'Aggressive') -or $ClearBrowserCache)
    },
    # AGGRESSIVE
    [PSCustomObject]@{
        Id          = 'SteamHtmlCache'
        Name        = 'Steam HTML Cache'
        Tier        = 'Aggressive'
        Description = 'Steam embedded web view cache'
        Type        = 'Files'
        Paths       = @("$env:LOCALAPPDATA\Steam\htmlcache\*")
        Enabled     = ($Profile -eq 'Aggressive')
    },
    [PSCustomObject]@{
        Id          = 'ComponentCleanup'
        Name        = 'Component Cleanup'
        Tier        = 'Aggressive'
        Description = 'Windows StartComponentCleanup maintenance task'
        Type        = 'ComponentCleanup'
        Paths       = @()
        Enabled     = ($Profile -eq 'Aggressive')
    },
    [PSCustomObject]@{
        Id          = 'RecycleBin'
        Name        = 'Recycle Bin'
        Tier        = 'Aggressive'
        Description = 'Permanently empty files in Recycle Bin'
        Type        = 'RecycleBin'
        Paths       = @()
        Enabled     = ($Profile -eq 'Aggressive' -or $ClearRecycleBin)
    }
)

# Filter targets according to profile / CLI context
$targets = $allDefinitions | Where-Object {
    if ($Profile -eq 'Safe') {
        return $_.Tier -eq 'Safe' -or $_.Enabled
    } elseif ($Profile -eq 'Developer') {
        return $_.Tier -in @('Safe', 'Developer') -or $_.Enabled
    } else {
        return $true
    }
}

# Precalculate estimated size for each target
foreach ($t in $targets) {
    $size = [long]0
    switch ($t.Type) {
        'Files' {
            foreach ($p in $t.Paths) { $size += Get-DirSize $p }
        }
        'Browser' {
            foreach ($p in $t.Paths) { $size += Get-DirSize $p }
        }
        'Npm' {
            foreach ($p in $t.Paths) { $size += Get-DirSize $p }
        }
        'Pnpm' {
            foreach ($p in $t.Paths) { $size += Get-DirSize $p }
        }
        'RecycleBin' {
            $size = Get-RecycleBinSize
        }
        'ComponentCleanup' {
            $size = 0
        }
    }
    $t | Add-Member -NotePropertyName 'EstimatedSize' -NotePropertyValue $size -Force
}

# ------------------------------------------------------------------------------
# Dry Run (-WhatIf) Mode (CLI)
# ------------------------------------------------------------------------------
if ($PSBoundParameters.ContainsKey('WhatIf')) {
    Write-Host "[DRY RUN] Storage Cleanup ($Profile Profile)"
    $totalPotentialBytes = [long]0

    foreach ($target in $targets) {
        if ($target.EstimatedSize -gt 0) {
            $totalPotentialBytes += $target.EstimatedSize
            $nameWithDots = ($target.Name + ' ' + ('.' * 30)).Substring(0, 26)
            Write-Host ("{0} {1}  ({2})" -f $nameWithDots, (Format-Size $target.EstimatedSize), $target.Description)
        } elseif ($target.Type -eq 'ComponentCleanup') {
            $nameWithDots = ($target.Name + ' ' + ('.' * 30)).Substring(0, 26)
            Write-Host ("{0} (Windows Task: StartComponentCleanup)" -f $nameWithDots)
        }
    }

    Write-Host ("Potential cleanup: {0}" -f (Format-Size $totalPotentialBytes))
    return
}

# ------------------------------------------------------------------------------
# GUI Mode: Native Windows Forms Checklist Dialog
# ------------------------------------------------------------------------------
# Default is GUI mode unless -NoGui is explicitly passed
$runGui = (-not $NoGui)

$selectedTargets = @()

if ($runGui) {
    [System.Windows.Forms.Application]::EnableVisualStyles()
    
    # --------------------------------------------------------------------------
    # Modern Dark Theme Palette (Catppuccin Mocha / Developer Dark)
    # --------------------------------------------------------------------------
    $cBgMain       = [System.Drawing.Color]::FromArgb(26, 27, 38)     # Deep dark slate #1a1b26
    $cBgCard       = [System.Drawing.Color]::FromArgb(36, 40, 59)     # Subtle card #24283b
    $cBorder       = [System.Drawing.Color]::FromArgb(65, 72, 104)    # Border #414868
    $cTextPrimary  = [System.Drawing.Color]::FromArgb(240, 243, 246)  # High-contrast white #f0f3f6
    $cTextSecondary= [System.Drawing.Color]::FromArgb(169, 177, 214)  # Soft secondary gray #a9b1d6
    $cTextDim      = [System.Drawing.Color]::FromArgb(154, 165, 206)  # High-contrast metadata #9aa5ce (5.2:1 WCAG AA)
    $cAccentBlue   = [System.Drawing.Color]::FromArgb(122, 162, 247)  # Vibrant accent #7aa2f7
    $cBtnPrimary   = [System.Drawing.Color]::FromArgb(61, 89, 161)    # Primary action blue #3d59a1
    $cBtnHover     = [System.Drawing.Color]::FromArgb(41, 46, 66)     # Button secondary #292e42
    
    $fntTitle      = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
    $fntCategory   = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)
    $fntSize       = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $fntDesc       = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Regular)
    $fntBtn        = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Regular)
    $fntBtnBold    = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)

    $form = New-Object System.Windows.Forms.Form
    $form.Text = "Storage Cleanup"
    $form.Size = New-Object System.Drawing.Size(600, 640)
    $form.StartPosition = "CenterScreen"
    $form.FormBorderStyle = "FixedDialog"
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false
    $form.TopMost = $true
    $form.BackColor = $cBgMain
    $form.ForeColor = $cTextPrimary

    # Title label
    $lblHeader = New-Object System.Windows.Forms.Label
    $lblHeader.Text = "Select categories to clean"
    $lblHeader.Font = $fntTitle
    $lblHeader.ForeColor = $cTextPrimary
    $lblHeader.Location = New-Object System.Drawing.Point(22, 16)
    $lblHeader.Size = New-Object System.Drawing.Size(540, 26)
    $form.Controls.Add($lblHeader)

    # Scrollable panel for category cards
    $panel = New-Object System.Windows.Forms.Panel
    $panel.Location = New-Object System.Drawing.Point(22, 48)
    $panel.Size = New-Object System.Drawing.Size(540, 440)
    $panel.AutoScroll = $true
    $panel.BorderStyle = "None"
    $panel.BackColor = $cBgMain
    $form.Controls.Add($panel)

    $checkboxes = @()
    $yOffset = 4

    $currentTier = ""
    foreach ($t in $targets) {
        if ($t.Tier -ne $currentTier -and $Profile -ne 'Safe') {
            $currentTier = $t.Tier
            $lblTier = New-Object System.Windows.Forms.Label
            $lblTier.Text = "$($currentTier.ToUpper()) CATEGORIES"
            $lblTier.Font = New-Object System.Drawing.Font("Segoe UI", 8.5, [System.Drawing.FontStyle]::Bold)
            $lblTier.ForeColor = $cAccentBlue
            $lblTier.Location = New-Object System.Drawing.Point(4, $yOffset)
            $lblTier.Size = New-Object System.Drawing.Size(510, 20)
            $panel.Controls.Add($lblTier)
            $yOffset += 24
        }

        # Card container panel for clean visual row
        $card = New-Object System.Windows.Forms.Panel
        $card.Location = New-Object System.Drawing.Point(4, $yOffset)
        $card.Size = New-Object System.Drawing.Size(512, 54)
        $card.BackColor = $cBgCard
        $card.BorderStyle = "FixedSingle"

        # Checkbox
        $cb = New-Object System.Windows.Forms.CheckBox
        $cb.Location = New-Object System.Drawing.Point(12, 16)
        $cb.Size = New-Object System.Drawing.Size(20, 20)
        $cb.Checked = $false  # UNCHECKED by default
        $cb.Tag = $t
        $card.Controls.Add($cb)

        # Category Name
        $lblName = New-Object System.Windows.Forms.Label
        $lblName.Text = $t.Name
        $lblName.Font = $fntCategory
        $lblName.ForeColor = $cTextPrimary
        $lblName.Location = New-Object System.Drawing.Point(38, 8)
        $lblName.Size = New-Object System.Drawing.Size(320, 20)
        $lblName.AutoEllipsis = $true
        # Clicking text also toggles checkbox
        $lblName.Add_Click({ $cb.Checked = -not $cb.Checked })
        $card.Controls.Add($lblName)

        # Category Description (clean subtitle, no ASCII tree)
        $lblDesc = New-Object System.Windows.Forms.Label
        $lblDesc.Text = $t.Description
        $lblDesc.Font = $fntDesc
        $lblDesc.ForeColor = $cTextSecondary
        $lblDesc.Location = New-Object System.Drawing.Point(38, 29)
        $lblDesc.Size = New-Object System.Drawing.Size(350, 18)
        $lblDesc.AutoEllipsis = $true
        $lblDesc.Add_Click({ $cb.Checked = -not $cb.Checked })
        $card.Controls.Add($lblDesc)

        # Size badge on top right
        $sizeStr = if ($t.Type -eq 'ComponentCleanup') { "Windows Task" } else { Format-Size $t.EstimatedSize }
        $lblSize = New-Object System.Windows.Forms.Label
        $lblSize.Text = $sizeStr
        $lblSize.Font = $fntSize
        $lblSize.ForeColor = if ($t.EstimatedSize -gt 0) { $cAccentBlue } else { $cTextDim }
        $lblSize.TextAlign = "MiddleRight"
        $lblSize.Location = New-Object System.Drawing.Point(390, 16)
        $lblSize.Size = New-Object System.Drawing.Size(110, 20)
        $card.Controls.Add($lblSize)

        $panel.Controls.Add($card)
        $checkboxes += $cb
        $yOffset += 60
    }

    # Summary label for estimated reclaimable
    $lblEstimate = New-Object System.Windows.Forms.Label
    $lblEstimate.Text = "Estimated reclaimable: 0 KB"
    $lblEstimate.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
    $lblEstimate.ForeColor = $cAccentBlue
    $lblEstimate.Location = New-Object System.Drawing.Point(22, 500)
    $lblEstimate.Size = New-Object System.Drawing.Size(540, 24)
    $form.Controls.Add($lblEstimate)

    # Function to recalculate estimated size
    $updateEstimate = {
        $sum = [long]0
        foreach ($c in $checkboxes) {
            if ($c.Checked) {
                $sum += $c.Tag.EstimatedSize
            }
        }
        $lblEstimate.Text = "Estimated reclaimable: $(Format-Size $sum)"
    }

    foreach ($cb in $checkboxes) {
        $cb.Add_CheckedChanged($updateEstimate)
    }

    # Select All Button
    $btnSelectAll = New-Object System.Windows.Forms.Button
    $btnSelectAll.Text = "Select All"
    $btnSelectAll.Font = $fntBtn
    $btnSelectAll.BackColor = $cBtnHover
    $btnSelectAll.ForeColor = $cTextPrimary
    $btnSelectAll.FlatStyle = "Flat"
    $btnSelectAll.FlatAppearance.BorderColor = $cBorder
    $btnSelectAll.Location = New-Object System.Drawing.Point(22, 540)
    $btnSelectAll.Size = New-Object System.Drawing.Size(95, 34)
    $btnSelectAll.Add_Click({
        foreach ($c in $checkboxes) { $c.Checked = $true }
    })
    $form.Controls.Add($btnSelectAll)

    # Clear All Button
    $btnClearAll = New-Object System.Windows.Forms.Button
    $btnClearAll.Text = "Clear All"
    $btnClearAll.Font = $fntBtn
    $btnClearAll.BackColor = $cBtnHover
    $btnClearAll.ForeColor = $cTextPrimary
    $btnClearAll.FlatStyle = "Flat"
    $btnClearAll.FlatAppearance.BorderColor = $cBorder
    $btnClearAll.Location = New-Object System.Drawing.Point(125, 540)
    $btnClearAll.Size = New-Object System.Drawing.Size(95, 34)
    $btnClearAll.Add_Click({
        foreach ($c in $checkboxes) { $c.Checked = $false }
    })
    $form.Controls.Add($btnClearAll)

    # Cancel Button
    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Text = "Cancel"
    $btnCancel.Font = $fntBtn
    $btnCancel.BackColor = $cBtnHover
    $btnCancel.ForeColor = $cTextPrimary
    $btnCancel.FlatStyle = "Flat"
    $btnCancel.FlatAppearance.BorderColor = $cBorder
    $btnCancel.DialogResult = "Cancel"
    $btnCancel.Location = New-Object System.Drawing.Point(345, 540)
    $btnCancel.Size = New-Object System.Drawing.Size(100, 34)
    $form.Controls.Add($btnCancel)
    $form.CancelButton = $btnCancel

    # Clean Button
    $btnClean = New-Object System.Windows.Forms.Button
    $btnClean.Text = "Clean"
    $btnClean.Font = $fntBtnBold
    $btnClean.BackColor = $cBtnPrimary
    $btnClean.ForeColor = [System.Drawing.Color]::White
    $btnClean.FlatStyle = "Flat"
    $btnClean.FlatAppearance.BorderColor = $cAccentBlue
    $btnClean.DialogResult = "OK"
    $btnClean.Location = New-Object System.Drawing.Point(455, 540)
    $btnClean.Size = New-Object System.Drawing.Size(105, 34)
    $form.Controls.Add($btnClean)
    $form.AcceptButton = $btnClean

    $dialogResult = $form.ShowDialog()

    if ($dialogResult -ne [System.Windows.Forms.DialogResult]::OK) {
        # Cancelled or closed without clean: do nothing and do not write to log
        return
    }

    # Extract selected targets
    foreach ($c in $checkboxes) {
        if ($c.Checked) {
            $selectedTargets += $c.Tag
        }
    }

    if ($selectedTargets.Count -eq 0) {
        # User clicked Clean with nothing checked: exit cleanly
        return
    }
} else {
    # Non-GUI mode: execute all enabled targets in profile
    $selectedTargets = $targets
}

# ------------------------------------------------------------------------------
# Cleanup Execution Engine
# ------------------------------------------------------------------------------
$categories = @()
$componentCleanupStarted = $false
$failureCount = 0

foreach ($target in $selectedTargets) {
    $catResult = [PSCustomObject]@{
        Name       = $target.Name
        Status     = 'Pending'
        FreedBytes = [long]0
    }

    try {
        if ($PSCmdlet.ShouldProcess($target.Name, 'Storage Cleanup')) {
            switch ($target.Type) {
                'Files' {
                    $catResult.FreedBytes = Clean-TargetPaths -Paths $target.Paths
                }
                'Browser' {
                    $runningBrowsers = Get-Process chrome, msedge -ErrorAction SilentlyContinue
                    if ($runningBrowsers) {
                        throw "Browsers are currently running"
                    }
                    $catResult.FreedBytes = Clean-TargetPaths -Paths $target.Paths
                }
                'Npm' {
                    if (Get-Command npm -ErrorAction SilentlyContinue) {
                        if ($ClearNpmCache) {
                            $sizeBefore = Get-DirSize "$env:LOCALAPPDATA\npm-cache"
                            npm cache clean --force 2>$null | Out-Null
                            $sizeAfter = Get-DirSize "$env:LOCALAPPDATA\npm-cache"
                            $catResult.FreedBytes = [math]::Max([long]0, ($sizeBefore - $sizeAfter))
                        } else {
                            npm cache verify 2>$null | Out-Null
                            $catResult.FreedBytes = 0
                        }
                    }
                }
                'Pnpm' {
                    if (Get-Command pnpm -ErrorAction SilentlyContinue) {
                        $pnpmStorePath = "$env:LOCALAPPDATA\pnpm\store"
                        $sizeBefore = Get-DirSize $pnpmStorePath
                        pnpm store prune 2>$null | Out-Null
                        $sizeAfter = Get-DirSize $pnpmStorePath
                        $catResult.FreedBytes = [math]::Max([long]0, ($sizeBefore - $sizeAfter))
                    }
                }
                'ComponentCleanup' {
                    schtasks.exe /Run /TN '\Microsoft\Windows\Servicing\StartComponentCleanup' 2>$null | Out-Null
                    $componentCleanupStarted = $true
                }
                'RecycleBin' {
                    $binBefore = Get-RecycleBinSize
                    Clear-RecycleBin -Force -ErrorAction Stop
                    $binAfter = Get-RecycleBinSize
                    $catResult.FreedBytes = [math]::Max([long]0, ($binBefore - $binAfter))
                }
            }
        }
        $catResult.Status = 'Cleaned'
    } catch {
        $catResult.Status = 'Skipped'
        $failureCount++
    }

    $categories += $catResult
}

# Calculate summary metrics
$totalFreed = [long]0
foreach ($c in $categories) { $totalFreed += $c.FreedBytes }

$cleanedList = ($categories | Where-Object { $_.Status -eq 'Cleaned' } | Select-Object -ExpandProperty Name)
$cleanedCount = $cleanedList.Count
$skippedCount = ($categories | Where-Object { $_.Status -eq 'Skipped' }).Count

$selectedNames = ($selectedTargets | Select-Object -ExpandProperty Name) -join ', '
$cleanedSummary = if ($cleanedList.Count -gt 0) { $cleanedList -join ', ' } else { 'None' }

$skippedMessage = if ($skippedCount -gt 0) { "Skipped: $skippedCount (access denied)" } else { "Skipped: 0" }
$componentMsg = if ($componentCleanupStarted) { "`nComponent Cleanup started" } else { "" }

# Append to circular log
try {
    $logDir = if ($PSScriptRoot) { Join-Path $PSScriptRoot "logs" } else { Join-Path $env:USERPROFILE ".glzr\logs" }
    if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
    $logFile = Join-Path $logDir "cleanup.log"
    $timestamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    $logEntry = "$timestamp StorageCleanup Selected: $selectedNames Freed: $(Format-Size $totalFreed) Cleaned: $cleanedCount Skipped: $skippedCount Failures: $failureCount"
    Add-Content -Path $logFile -Value $logEntry -Encoding utf8
    if (Test-Path $logFile) {
        $lines = Get-Content -Path $logFile -ErrorAction SilentlyContinue
        if ($lines.Count -gt 50) {
            $lines | Select-Object -Last 50 | Set-Content -Path $logFile -Encoding utf8
        }
    }
} catch {}

# Show balloon notification
$notify = New-Object System.Windows.Forms.NotifyIcon
$notify.Icon = [System.Drawing.SystemIcons]::Information
$notify.BalloonTipTitle = "Storage Cleanup"
$notify.BalloonTipText = "Freed: $(Format-Size $totalFreed)`nCleaned: $cleanedSummary`n$skippedMessage$componentMsg"
$notify.BalloonTipIcon = [System.Windows.Forms.ToolTipIcon]::Info
$notify.Visible = $true
$notify.ShowBalloonTip(3000)

Start-Sleep -Seconds 3
$notify.Visible = $false
$notify.Dispose()

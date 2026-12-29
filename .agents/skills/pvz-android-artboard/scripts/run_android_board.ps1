[CmdletBinding()]
param(
    [string]$GodotBin = "",
    [string]$FromScreenshot = "",
    [string]$Resolution = "2000x909",
    [double]$SafeLeft = 80,
    [double]$SafeTop = 0,
    [double]$SafeRight = 0,
    [double]$SafeBottom = 0,
    [ValidateSet("auto", "standard", "large", "xlarge")]
    [string]$FontPreset = "large",
    [string]$Only = "",
    [string]$OutDir = "tmp/android_board",
    [int]$TimeoutSec = 180,
    [switch]$Open
)

$ErrorActionPreference = "Stop"

# Script lives at .agents/skills/pvz-android-artboard/scripts/run_android_board.ps1 -> 4 levels up is repo root
$ProjectRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)))
if (-not (Test-Path (Join-Path $ProjectRoot "project.godot"))) {
    Write-Host "[FAIL] Cannot locate project.godot from $PSScriptRoot (resolved: $ProjectRoot)"
    exit 1
}

if (-not [string]::IsNullOrWhiteSpace($FromScreenshot)) {
    if (-not (Test-Path $FromScreenshot)) {
        Write-Host "[FAIL] -FromScreenshot file not found: $FromScreenshot"
        exit 1
    }
    if (-not $PSBoundParameters.ContainsKey("Resolution")) {
        Add-Type -AssemblyName System.Drawing
        $refImg = [System.Drawing.Image]::FromFile((Resolve-Path $FromScreenshot).Path)
        try {
            $Resolution = "{0}x{1}" -f $refImg.Width, $refImg.Height
            Write-Host "[info] Auto-detected resolution from screenshot: $Resolution ($FromScreenshot)"
        }
        finally {
            $refImg.Dispose()
        }
    }
}

function Resolve-GodotConsole {
    param([string]$Requested)
    $candidates = @()
    if (-not [string]::IsNullOrWhiteSpace($Requested)) { $candidates += $Requested }
    if (-not [string]::IsNullOrWhiteSpace($env:GODOT_BIN)) { $candidates += $env:GODOT_BIN }
    $candidates += "D:\dev_sofeware\tools\godot4.7\Godot_v4.7.2-stable_win64_console.exe"
    $candidates += "D:\dev\godot\Godot_v4.7-stable_win64_console.exe"
    $cmd = Get-Command godot_console -ErrorAction SilentlyContinue
    if ($cmd) { $candidates += $cmd.Source }
    foreach ($c in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($c) -and (Test-Path $c)) {
            return (Resolve-Path $c).Path
        }
    }
    return $null
}

$GodotExe = Resolve-GodotConsole -Requested $GodotBin
if (-not $GodotExe) {
    Write-Host "[FAIL] Godot console executable not found. Set -GodotBin or `$env:GODOT_BIN."
    exit 1
}

$AbsOutDir = if ([System.IO.Path]::IsPathRooted($OutDir)) { $OutDir } else { Join-Path $ProjectRoot $OutDir }
New-Item -ItemType Directory -Force -Path $AbsOutDir | Out-Null

$userArgs = @(
    "--out=$AbsOutDir",
    "--res=$Resolution",
    "--safe-left=$SafeLeft",
    "--safe-top=$SafeTop",
    "--safe-right=$SafeRight",
    "--safe-bottom=$SafeBottom",
    "--font-preset=$FontPreset"
)
if (-not [string]::IsNullOrWhiteSpace($Only)) {
    $userArgs += "--only=$Only"
}

$uid = [System.Guid]::NewGuid().ToString("N")
$outLog = Join-Path $env:TEMP "pvz_ab_out_$uid.log"
$errLog = Join-Path $env:TEMP "pvz_ab_err_$uid.log"

$argStr = "--path `"$ProjectRoot`" --position 4000,-4000 --resolution 320x180 --fixed-fps 60 res://tools/android_board/capture_android_screens.tscn -- " + ($userArgs -join " ")

Write-Host "========================================"
Write-Host " PVZ Roguelike - Android Artboard Capture"
Write-Host " Godot : $GodotExe"
Write-Host " Res   : $Resolution | Safe(L/T/R/B): $SafeLeft/$SafeTop/$SafeRight/$SafeBottom | Font: $FontPreset"
Write-Host " Out   : $AbsOutDir"
Write-Host "========================================"

$sw = [System.Diagnostics.Stopwatch]::StartNew()
$proc = Start-Process -FilePath $GodotExe `
    -ArgumentList $argStr `
    -WorkingDirectory $ProjectRoot `
    -NoNewWindow -PassThru `
    -RedirectStandardOutput $outLog `
    -RedirectStandardError $errLog
$null = $proc.Handle

$timedOut = $false
$parseFailed = $false
try {
    while (-not $proc.HasExited) {
        if ($sw.Elapsed.TotalSeconds -ge $TimeoutSec) {
            $timedOut = $true
            cmd /c "taskkill /PID $($proc.Id) /T /F >nul 2>&1" | Out-Null
            break
        }
        if (Test-Path $errLog) {
            try {
                $fs = New-Object System.IO.FileStream($errLog, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8)
                $errProbe = $sr.ReadToEnd()
                $sr.Close(); $fs.Close()
                if ($errProbe -match '(Parse Error:|Compile Error:|Failed to load script)') {
                    $parseFailed = $true
                    Start-Sleep -Milliseconds 300
                    cmd /c "taskkill /PID $($proc.Id) /T /F >nul 2>&1" | Out-Null
                    break
                }
            }
            catch { }
        }
        Start-Sleep -Milliseconds 200
    }
    $proc.WaitForExit(3000) | Out-Null
    $exitCode = if ($timedOut) { -1 } else { [int]$proc.ExitCode }
    $stdoutText = if (Test-Path $outLog) { [System.IO.File]::ReadAllText($outLog, [System.Text.Encoding]::UTF8) } else { "" }
    $stderrText = if (Test-Path $errLog) { [System.IO.File]::ReadAllText($errLog, [System.Text.Encoding]::UTF8) } else { "" }
}
finally {
    if ($proc -and -not $proc.HasExited) {
        cmd /c "taskkill /PID $($proc.Id) /T /F >nul 2>&1" | Out-Null
    }
    if (Test-Path $outLog) { Remove-Item $outLog -Force -ErrorAction SilentlyContinue }
    if (Test-Path $errLog) { Remove-Item $errLog -Force -ErrorAction SilentlyContinue }
}
$sw.Stop()

Write-Host $stdoutText
$errPattern = '(?m)(^|\s)(ERROR:|SCRIPT ERROR:|Parse Error:|Compile Error:|ObjectDB instances leaked|RID allocations of type)'
$errLines = @()
if ($stderrText -match $errPattern) {
    $errLines = @($stderrText -split "`r?`n" | Where-Object { $_ -match $errPattern -or $_ -match '^\s+at:' })
}

if ($parseFailed -or $timedOut -or $exitCode -ne 0 -or $stdoutText -notmatch '\[android_board\] DONE') {
    Write-Host "[FAIL] Capture failed (exit=$exitCode, parseFailed=$parseFailed, timeout=$timedOut, elapsed=$([Math]::Round($sw.Elapsed.TotalSeconds, 1))s)"
    if (-not [string]::IsNullOrWhiteSpace($stderrText)) {
        Write-Host "--- STDERR ---"
        Write-Host $stderrText
    }
    exit 1
}

if ($errLines.Count -gt 0) {
    Write-Host "[WARN] Stderr errors/leaks detected ($($errLines.Count) lines):"
    $errLines | Select-Object -First 30 | ForEach-Object { Write-Host "  $_" }
}

$builderPath = Join-Path $PSScriptRoot "build_board.mjs"
node $builderPath $AbsOutDir
if ($LASTEXITCODE -ne 0) {
    Write-Host "[FAIL] build_board.mjs failed with exit code $LASTEXITCODE"
    exit 1
}

$manifestPath = Join-Path $AbsOutDir "manifest.json"
$manifest = Get-Content $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
Write-Host ""
Write-Host "Audit Summary ($($manifest.device.resolution[0])x$($manifest.device.resolution[1]), logical $($manifest.device.logical_size[0])x$($manifest.device.logical_size[1])):"
Write-Host ("{0,-22} {1,6} {2,6} {3,6} {4,6} {5,6} {6,6}" -f "Screen", "MinF", "Small", "Ovrlp", "OOB", "Safe", "Clip")
Write-Host ("-" * 66)
foreach ($s in $manifest.screens) {
    $sm = $s.audit.summary
    Write-Host ("{0,-22} {1,6} {2,6} {3,6} {4,6} {5,6} {6,6}" -f $s.id, $sm.min_font_size, $sm.font_small_count, $sm.overlap_count, $sm.out_of_bounds_count, $sm.safe_area_count, $sm.text_clip_count)
}

$boardHtml = Join-Path $AbsOutDir "board.html"
Write-Host ""
Write-Host "[PASS] Done in $([Math]::Round($sw.Elapsed.TotalSeconds, 1))s -> $boardHtml"

if ($Open) {
    Start-Process $boardHtml
}

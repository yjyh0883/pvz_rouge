[CmdletBinding()]
param(
    [string]$GodotBin = "",
    [ValidateSet("full", "fast")]
    [string]$Mode = "full",
    [string]$Suite = "",
    [switch]$ForceImport,
    [switch]$SkipImport,
    [switch]$SkipSmoke,
    [switch]$SkipTests,
    [int]$TimeoutSec = 0
)

$ErrorActionPreference = "Stop"

# Script lives at .agents/skills/godot-headless-qa/scripts/qa_check.ps1 -> 4 levels up is repo root
$ProjectRoot = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)))
if (-not (Test-Path (Join-Path $ProjectRoot "project.godot"))) {
    Write-Host "[FAIL] Cannot locate project.godot from $PSScriptRoot (resolved: $ProjectRoot)"
    exit 1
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

$ErrorPattern = '(?m)(^|\s)(ERROR:|SCRIPT ERROR:|Parse Error:|ObjectDB instances leaked|RID allocations of type)'

function Invoke-GodotStep {
    param(
        [string]$Label,
        [string]$ArgString,
        [int]$StepTimeoutSec = 120
    )
    $uid = [System.Guid]::NewGuid().ToString("N")
    $outFile = Join-Path $env:TEMP "pvz_qa_out_$uid.log"
    $errFile = Join-Path $env:TEMP "pvz_qa_err_$uid.log"
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $timedOut = $false
    try {
        $proc = Start-Process -FilePath $GodotExe `
            -ArgumentList $ArgString `
            -WorkingDirectory $ProjectRoot `
            -NoNewWindow -PassThru `
            -RedirectStandardOutput $outFile `
            -RedirectStandardError $errFile
        $null = $proc.Handle

        $exited = $false
        while (-not $proc.WaitForExit(1000)) {
            if ($sw.Elapsed.TotalSeconds -ge $StepTimeoutSec) {
                $timedOut = $true
                break
            }
            if (Test-Path $errFile) {
                try {
                    $fs = New-Object System.IO.FileStream($errFile, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                    $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8)
                    $errProbe = $sr.ReadToEnd()
                    $sr.Close(); $fs.Close()
                    if ($errProbe -match '(Parse Error:|Compile Error:|Failed to load script)') {
                        Start-Sleep -Milliseconds 500
                        break
                    }
                }
                catch { }
            }
        }
        if ($proc.HasExited) {
            $proc.WaitForExit()
            $exitCode = [int]$proc.ExitCode
        }
        else {
            if (-not $timedOut -and $sw.Elapsed.TotalSeconds -ge $StepTimeoutSec) {
                $timedOut = $true
            }
            $exitCode = -1
            cmd /c "taskkill /PID $($proc.Id) /T /F >nul 2>&1" | Out-Null
            $proc.WaitForExit(2000) | Out-Null
        }
        $sw.Stop()

        $stdoutText = if (Test-Path $outFile) { [System.IO.File]::ReadAllText($outFile, [System.Text.Encoding]::UTF8) } else { "" }
        $stderrText = if (Test-Path $errFile) { [System.IO.File]::ReadAllText($errFile, [System.Text.Encoding]::UTF8) } else { "" }

        $errLines = @()
        if ($stderrText -match $ErrorPattern) {
            $errLines += ($stderrText -split "`r?`n" | Where-Object { $_ -match $ErrorPattern -or $_ -match '^\s+at:' })
        }

        return [PSCustomObject]@{
            Label      = $Label
            ExitCode   = $exitCode
            TimedOut   = $timedOut
            ElapsedSec = [Math]::Round($sw.Elapsed.TotalSeconds, 1)
            Stdout     = $stdoutText
            Stderr     = $stderrText
            ErrorLines = $errLines
        }
    }
    finally {
        if ($proc -and -not $proc.HasExited) {
            cmd /c "taskkill /PID $($proc.Id) /T /F >nul 2>&1" | Out-Null
        }
        if (Test-Path $outFile) { Remove-Item $outFile -Force -ErrorAction SilentlyContinue }
        if (Test-Path $errFile) { Remove-Item $errFile -Force -ErrorAction SilentlyContinue }
    }
}

function Show-StepErrors {
    param([object]$Result)
    if ($Result.TimedOut) {
        Write-Host "       [TIMEOUT] Process killed after $($Result.ElapsedSec)s"
    }
    if ($Result.ErrorLines.Count -gt 0) {
        $Result.ErrorLines | Select-Object -First 20 | ForEach-Object { Write-Host "       $_" }
    }
    elseif (-not [string]::IsNullOrWhiteSpace($Result.Stderr)) {
        ($Result.Stderr -split "`r?`n" | Where-Object { $_.Trim() -ne "" } | Select-Object -First 20) | ForEach-Object {
            Write-Host "       $_"
        }
    }
}

function Test-NeedsImport {
    param([string]$Root)
    $importedDir = Join-Path $Root ".godot\imported"
    if (-not (Test-Path $importedDir)) { return $true }
    try {
        $gitCmd = Get-Command git -ErrorAction SilentlyContinue
        if (-not $gitCmd) { return $true }
        $lines = git -C $Root status --porcelain -uall 2>$null
        if ($LASTEXITCODE -ne 0) { return $true }
        foreach ($line in $lines) {
            if ($line.Length -lt 4) { continue }
            $xy = $line.Substring(0, 2)
            if ($xy -match 'D') { continue }
            $relPath = $line.Substring(3).Trim().Trim('"')
            if ($relPath -match ' -> ') { $relPath = ($relPath -split ' -> ')[-1].Trim('"') }
            if ($relPath -match '\.gdshader$') { return $true }
            if ($relPath -match '\.(png|jpg|jpeg|webp|ogg|wav|mp3|ttf|otf)$') {
                $fullAsset = Join-Path $Root $relPath
                $fullImp = "$fullAsset.import"
                if (-not (Test-Path $fullImp)) { return $true }
                if ((Get-Item $fullAsset).LastWriteTimeUtc -gt (Get-Item $fullImp).LastWriteTimeUtc) { return $true }
            }
            elseif ($xy -eq '??' -and $relPath -match '\.gd$') {
                $fullScript = Join-Path $Root $relPath
                if (-not (Test-Path "$fullScript.uid")) { return $true }
            }
        }
        return $false
    }
    catch {
        return $true
    }
}

$TotalSw = [System.Diagnostics.Stopwatch]::StartNew()
$FailedSteps = 0
$HasSuite = -not [string]::IsNullOrWhiteSpace($Suite)

$suiteNote = ""
if ($HasSuite) { $suiteNote = " | Suite: $Suite" }

Write-Host "========================================"
Write-Host " pvz_rouge - Headless QA Check"
Write-Host " Root : $ProjectRoot"
Write-Host " Godot: $GodotExe"
Write-Host " Mode : $Mode$suiteNote"
Write-Host "========================================"

# ---------------------------------------------------------------------------
# [1/5] Static constraints
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[STEP 1/5] Static constraints (<=300 lines, EventBus <=15 signals, tmp/.gdignore)..."
$step1Errors = 0

$scriptsDir = Join-Path $ProjectRoot "scripts"
$oversized = @()
$nearLimit = @()
Get-ChildItem -Path $scriptsDir -Recurse -Filter "*.gd" | ForEach-Object {
    $lineCount = [System.IO.File]::ReadAllText($_.FullName).Split("`n").Count
    $rel = $_.FullName.Substring($ProjectRoot.Length + 1).Replace('\', '/')
    if ($lineCount -gt 300) {
        $oversized += "$rel ($lineCount lines)"
    }
    elseif ($lineCount -ge 285) {
        $nearLimit += "$rel ($lineCount lines)"
    }
}

if ($oversized.Count -gt 0) {
    Write-Host "  [FAIL] Scripts exceeding 300 lines:"
    $oversized | ForEach-Object { Write-Host "         $_" }
    $step1Errors++
}
else {
    Write-Host "  [PASS] All scripts/**/*.gd <= 300 lines"
    if ($nearLimit.Count -gt 0) {
        Write-Host "  [WARN] Scripts near limit (285..300): $($nearLimit -join ', ')"
    }
}

$ebPath = Join-Path $ProjectRoot "scripts\core\event_bus.gd"
$ebLines = [System.IO.File]::ReadAllText($ebPath) -split "`r?`n"
$sigCount = ($ebLines | Where-Object { $_ -match '^signal ' }).Count
if ($sigCount -le 0 -or $sigCount -gt 15) {
    Write-Host "  [FAIL] EventBus signal count $sigCount (must be 1..15)"
    $step1Errors++
}
else {
    Write-Host "  [PASS] EventBus signal count: $sigCount / 15"
}

$tmpDir = Join-Path $ProjectRoot "tmp"
if ((Test-Path $tmpDir) -and -not (Test-Path (Join-Path $tmpDir ".gdignore"))) {
    Write-Host "  [FAIL] tmp/ exists without tmp/.gdignore (create empty tmp/.gdignore to prevent Godot import bloat)"
    $step1Errors++
}
else {
    Write-Host "  [PASS] tmp/.gdignore present"
}

if ($step1Errors -gt 0) { $FailedSteps++ }

# ---------------------------------------------------------------------------
# [2/5] Headless import (smart skip when no asset/import changes)
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[STEP 2/5] Headless --import..."
$shouldImport = $true
if ($SkipImport) {
    Write-Host "  [SKIP] -SkipImport set"
    $shouldImport = $false
}
elseif ($HasSuite -and -not $ForceImport) {
    Write-Host "  [SKIP] -Suite mode (use -ForceImport to run import)"
    $shouldImport = $false
}
elseif (-not $ForceImport -and -not (Test-NeedsImport -Root $ProjectRoot)) {
    Write-Host "  [SKIP] No asset/import changes detected (use -ForceImport to force)"
    $shouldImport = $false
}

if ($shouldImport) {
    $impT = if ($TimeoutSec -gt 0) { $TimeoutSec } else { 90 }
    $res = Invoke-GodotStep -Label "import" -ArgString "--headless --import --path `"$ProjectRoot`"" -StepTimeoutSec $impT
    if ($res.TimedOut -or $res.ExitCode -ne 0 -or $res.ErrorLines.Count -gt 0) {
        Write-Host "  [FAIL] Headless import failed (exit=$($res.ExitCode), errors=$($res.ErrorLines.Count), $($res.ElapsedSec)s)"
        Show-StepErrors -Result $res
        $FailedSteps++
    }
    else {
        Write-Host "  [PASS] Headless import clean (exit=0, 0 errors, $($res.ElapsedSec)s)"
    }
}

# ---------------------------------------------------------------------------
# [3/5] Data integrity validation
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[STEP 3/5] Resource validation (tools/validate_data.gd)..."
if ($HasSuite) {
    Write-Host "  [SKIP] -Suite mode"
}
else {
    $valT = if ($TimeoutSec -gt 0) { $TimeoutSec } else { 60 }
    $resVal = Invoke-GodotStep -Label "validate_data" -ArgString "--headless --path `"$ProjectRoot`" --script res://tools/validate_data.gd" -StepTimeoutSec $valT
    $valPass = (-not $resVal.TimedOut) -and ($resVal.ExitCode -eq 0) -and ($resVal.Stdout -match '\[validate_data\] PASS') -and ($resVal.ErrorLines.Count -eq 0)
    if (-not $valPass) {
        Write-Host "  [FAIL] validate_data.gd failed (exit=$($resVal.ExitCode), errors=$($resVal.ErrorLines.Count), $($resVal.ElapsedSec)s)"
        ($resVal.Stdout -split "`r?`n" | Where-Object { $_ -match 'FAIL|ERROR' } | Select-Object -First 15) | ForEach-Object {
            Write-Host "       $_"
        }
        Show-StepErrors -Result $resVal
        $FailedSteps++
    }
    else {
        Write-Host "  [PASS] validate_data.gd passed with 0 errors ($($resVal.ElapsedSec)s)"
    }
}

# ---------------------------------------------------------------------------
# [4/5] Headless parse & smoke
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[STEP 4/5] Headless parse & smoke (game.tscn / main_menu.tscn)..."
if ($SkipSmoke -or $HasSuite) {
    $why = if ($SkipSmoke) { "-SkipSmoke set" } else { "-Suite mode" }
    Write-Host "  [SKIP] $why"
}
else {
    $smokeFail = 0
    $smkT = if ($TimeoutSec -gt 0) { $TimeoutSec } else { 45 }
    $resGame = Invoke-GodotStep -Label "parse_game" -ArgString "--headless --quit --path `"$ProjectRoot`" res://scenes/game.tscn" -StepTimeoutSec $smkT
    if ($resGame.TimedOut -or $resGame.ExitCode -ne 0 -or $resGame.ErrorLines.Count -gt 0) {
        Write-Host "  [FAIL] scenes/game.tscn parse failed (exit=$($resGame.ExitCode), errors=$($resGame.ErrorLines.Count), $($resGame.ElapsedSec)s)"
        Show-StepErrors -Result $resGame
        $smokeFail++
    }
    else {
        Write-Host "  [PASS] scenes/game.tscn parse clean ($($resGame.ElapsedSec)s)"
    }

    $resMenu = Invoke-GodotStep -Label "smoke_menu" -ArgString "--headless --quit-after 30 --path `"$ProjectRoot`" res://scenes/main_menu.tscn" -StepTimeoutSec $smkT
    if ($resMenu.TimedOut -or $resMenu.ExitCode -ne 0 -or $resMenu.ErrorLines.Count -gt 0) {
        Write-Host "  [FAIL] scenes/main_menu.tscn smoke failed (exit=$($resMenu.ExitCode), errors=$($resMenu.ErrorLines.Count), $($resMenu.ElapsedSec)s)"
        Show-StepErrors -Result $resMenu
        $smokeFail++
    }
    else {
        Write-Host "  [PASS] scenes/main_menu.tscn 30-frame smoke clean ($($resMenu.ElapsedSec)s)"
    }
    if ($smokeFail -gt 0) { $FailedSteps++ }
}

# ---------------------------------------------------------------------------
# [5/5] Full headless test suite (with fast parse pre-check & watchdog)
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[STEP 5/5] Headless test suite (tools/tests/test_runner.tscn)..."
if ($SkipTests) {
    Write-Host "  [SKIP] -SkipTests set"
}
else {
    $userArgs = @()
    if ($HasSuite) { $userArgs += "--suite=$Suite" }
    elseif ($Mode -eq "fast") { $userArgs += "--fast" }
    $extraArgStr = if ($userArgs.Count -gt 0) { " -- " + ($userArgs -join " ") } else { "" }
    $testT = if ($TimeoutSec -gt 0) { $TimeoutSec } elseif ($HasSuite) { 90 } elseif ($Mode -eq "fast") { 120 } else { 240 }

    $resTest = Invoke-GodotStep -Label "test_runner" -ArgString "--headless --path `"$ProjectRoot`" --fixed-fps 60 res://tools/tests/test_runner.tscn$extraArgStr" -StepTimeoutSec $testT
    $failMatches = @($resTest.Stdout -split "`r?`n" | Where-Object { $_ -match '\[FAIL\]' })
    $summaryLines = @($resTest.Stdout -split "`r?`n" | Where-Object { $_ -match '\[TIMING\]|PASS|FAIL|===|总计|通过|失败' } | Select-Object -Last 8)

    if ($resTest.TimedOut -or $resTest.ExitCode -ne 0 -or $failMatches.Count -gt 0 -or $resTest.ErrorLines.Count -gt 0) {
        Write-Host "  [FAIL] test_runner.tscn failed (exit=$($resTest.ExitCode), fail_lines=$($failMatches.Count), stderr_errors=$($resTest.ErrorLines.Count), $($resTest.ElapsedSec)s)"
        $failMatches | Select-Object -First 15 | ForEach-Object { Write-Host "       $_" }
        Show-StepErrors -Result $resTest
        $FailedSteps++
    }
    else {
        Write-Host "  [PASS] test_runner.tscn passed (exit=0, 0 FAIL, 0 stderr errors/leaks, $($resTest.ElapsedSec)s)"
        $summaryLines | ForEach-Object { Write-Host "         $_" }
    }
}

$TotalSw.Stop()
$TotalSec = [Math]::Round($TotalSw.Elapsed.TotalSeconds, 1)
Write-Host ""
Write-Host "========================================"
if ($FailedSteps -gt 0) {
    Write-Host " RESULT: FAIL ($FailedSteps failed step(s), ${TotalSec}s)"
    Write-Host "========================================"
    exit 1
}
else {
    Write-Host " RESULT: PASS (${TotalSec}s)"
    Write-Host "========================================"
    exit 0
}

[CmdletBinding()]
param(
    [string]$GodotBin = "",
    [ValidateSet("full", "fast")]
    [string]$Mode = "full",
    [string]$Suite = "",
    [switch]$Changed,
    [switch]$ForceImport,
    [switch]$SkipImport,
    [switch]$SkipSmoke,
    [switch]$StandaloneSmoke,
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

function Start-GodotStep {
    param(
        [string]$Label,
        [string]$ArgString,
        [int]$StepTimeoutSec = 120
    )
    $uid = [System.Guid]::NewGuid().ToString("N")
    $outFile = Join-Path $env:TEMP "pvz_qa_out_$uid.log"
    $errFile = Join-Path $env:TEMP "pvz_qa_err_$uid.log"
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $proc = Start-Process -FilePath $GodotExe `
        -ArgumentList $ArgString `
        -WorkingDirectory $ProjectRoot `
        -NoNewWindow -PassThru `
        -RedirectStandardOutput $outFile `
        -RedirectStandardError $errFile
    $null = $proc.Handle
    return @{
        Label          = $Label
        Proc           = $proc
        OutFile        = $outFile
        ErrFile        = $errFile
        Sw             = $sw
        StepTimeoutSec = $StepTimeoutSec
        TimedOut       = $false
        Done           = $false
        Result         = $null
    }
}

function Complete-GodotJob {
    param([hashtable]$Job)
    if ($Job.Done) { return $Job.Result }
    $Job.Done = $true
    $proc = $Job.Proc
    try {
        if ($proc.HasExited) {
            $proc.WaitForExit()
            $exitCode = [int]$proc.ExitCode
        }
        else {
            $exitCode = -1
            cmd /c "taskkill /PID $($proc.Id) /T /F >nul 2>&1" | Out-Null
            $proc.WaitForExit(2000) | Out-Null
        }
        $Job.Sw.Stop()
        $stdoutText = if (Test-Path $Job.OutFile) { [System.IO.File]::ReadAllText($Job.OutFile, [System.Text.Encoding]::UTF8) } else { "" }
        $stderrText = if (Test-Path $Job.ErrFile) { [System.IO.File]::ReadAllText($Job.ErrFile, [System.Text.Encoding]::UTF8) } else { "" }
        $errLines = @()
        if ($stderrText -match $ErrorPattern) {
            $errLines += ($stderrText -split "`r?`n" | Where-Object { $_ -match $ErrorPattern -or $_ -match '^\s+at:' })
        }
        $Job.Result = [PSCustomObject]@{
            Label      = $Job.Label
            ExitCode   = $exitCode
            TimedOut   = $Job.TimedOut
            ElapsedSec = [Math]::Round($Job.Sw.Elapsed.TotalSeconds, 1)
            Stdout     = $stdoutText
            Stderr     = $stderrText
            ErrorLines = $errLines
        }
    }
    finally {
        if ($proc -and -not $proc.HasExited) {
            cmd /c "taskkill /PID $($proc.Id) /T /F >nul 2>&1" | Out-Null
        }
        if (Test-Path $Job.OutFile) { Remove-Item $Job.OutFile -Force -ErrorAction SilentlyContinue }
        if (Test-Path $Job.ErrFile) { Remove-Item $Job.ErrFile -Force -ErrorAction SilentlyContinue }
    }
    return $Job.Result
}

function Wait-GodotJobs {
    param([hashtable[]]$Jobs)
    try {
        while ($true) {
            $pending = 0
            foreach ($job in $Jobs) {
                if ($job.Done) { continue }
                if ($job.Proc.HasExited) {
                    $null = Complete-GodotJob -Job $job
                    continue
                }
                if ($job.Sw.Elapsed.TotalSeconds -ge $job.StepTimeoutSec) {
                    $job.TimedOut = $true
                    $null = Complete-GodotJob -Job $job
                    continue
                }
                if (Test-Path $job.ErrFile) {
                    try {
                        $fs = New-Object System.IO.FileStream($job.ErrFile, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                        $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8)
                        $errProbe = $sr.ReadToEnd()
                        $sr.Close(); $fs.Close()
                        if ($errProbe -match '(Parse Error:|Compile Error:|Failed to load script)') {
                            Start-Sleep -Milliseconds 350
                            $null = Complete-GodotJob -Job $job
                            continue
                        }
                    }
                    catch { }
                }
                $pending++
            }
            if ($pending -eq 0) { break }
            Start-Sleep -Milliseconds 150
        }
    }
    finally {
        foreach ($job in $Jobs) {
            if (-not $job.Done) { $null = Complete-GodotJob -Job $job }
        }
    }
    $map = @{}
    foreach ($job in $Jobs) { $map[$job.Label] = $job.Result }
    return $map
}

function Invoke-GodotStep {
    param([string]$Label, [string]$ArgString, [int]$StepTimeoutSec = 120)
    $j = Start-GodotStep -Label $Label -ArgString $ArgString -StepTimeoutSec $StepTimeoutSec
    $res = Wait-GodotJobs -Jobs @($j)
    return $res[$Label]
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
            if ($relPath -match '\.(png|jpg|jpeg|webp|ogg|wav|mp3|ttf|otf)$') {
                $fullAsset = Join-Path $Root $relPath
                $fullImp = "$fullAsset.import"
                if (-not (Test-Path $fullImp)) { return $true }
                if ((Get-Item $fullAsset).LastWriteTimeUtc -gt (Get-Item $fullImp).LastWriteTimeUtc) { return $true }
            }
            elseif ($relPath -match '\.(gd|gdshader)$') {
                $fullFile = Join-Path $Root $relPath
                if (-not (Test-Path "$fullFile.uid")) { return $true }
            }
        }
        return $false
    }
    catch {
        return $true
    }
}

function Resolve-ChangedSuites {
    param([string]$Root)
    $raw = @()
    $raw += (git -C $Root diff --name-only 2>$null)
    $raw += (git -C $Root diff --cached --name-only 2>$null)
    $raw += (git -C $Root ls-files --others --exclude-standard 2>$null)
    $files = @($raw | Where-Object { $_ -and ($_ -notmatch '\.(md|uid|import|txt)$') -and ($_ -ne ".gitignore") } | Select-Object -Unique)
    if ($files.Count -eq 0 -or $files.Count -gt 10) { return "" }
    $suites = New-Object System.Collections.Generic.HashSet[string]
    foreach ($f in $files) {
        $p = $f.Replace('\', '/')
        if ($p -match '^(scripts/zombies/|resources/zombies/|assets/zombies/)') {
            "new_zombies,bugfix_9items,five_bugfixes_verify,combat" -split "," | ForEach-Object { $null = $suites.Add($_) }
        }
        elseif ($p -match '^(scripts/plants/|resources/plants/|scripts/projectiles/)') {
            "community_expansion,phase_a_plants,plants,bugfix_9items" -split "," | ForEach-Object { $null = $suites.Add($_) }
        }
        elseif ($p -match '^scripts/(ui/shop_|ui/settlement_|roguelike/post_battle_|ui/battle_settlement_)') {
            "sts_shop_flow,shop" -split "," | ForEach-Object { $null = $suites.Add($_) }
        }
        elseif ($p -match '^scripts/(roguelike/map_|ui/map_)') {
            "sts_map_fog_topology,map_ui_overhaul,sts_shop_flow" -split "," | ForEach-Object { $null = $suites.Add($_) }
        }
        elseif ($p -match '^scripts/maps/') {
            "weather_ecology_phase1,weather_trinkets,four_feature_upgrades" -split "," | ForEach-Object { $null = $suites.Add($_) }
        }
        elseif ($p -match '^scripts/izombie/') {
            $null = $suites.Add("izombie_mvp")
        }
        elseif ($p -match '^tools/tests/test_runner\.gd$') {
            return ""
        }
        else {
            return ""
        }
    }
    return ($suites -join ",")
}

$TotalSw = [System.Diagnostics.Stopwatch]::StartNew()
$FailedSteps = 0

if ($Changed -and [string]::IsNullOrWhiteSpace($Suite)) {
    $resolved = Resolve-ChangedSuites -Root $ProjectRoot
    if (-not [string]::IsNullOrWhiteSpace($resolved)) {
        $Suite = $resolved
    }
    else {
        $Mode = "fast"
    }
}

$HasSuite = -not [string]::IsNullOrWhiteSpace($Suite)
$suiteNote = if ($HasSuite) { " | Suite: $Suite" } elseif ($Changed) { " | Changed->fast" } else { "" }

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
# [2/5] Headless import (smart skip when no asset/uid changes)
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
    Write-Host "  [SKIP] No asset/uid changes detected (use -ForceImport to force)"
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
# [3/5] & [5/5] Parallel data validation + headless test suite
# ---------------------------------------------------------------------------
$runValidate = -not $HasSuite
$runTests = -not $SkipTests
$runStandaloneSmoke = (-not $SkipSmoke) -and (-not $HasSuite) -and ($StandaloneSmoke -or ($Mode -eq "full"))

$parallelJobs = @()
if ($runValidate) {
    $valT = if ($TimeoutSec -gt 0) { $TimeoutSec } else { 60 }
    $parallelJobs += (Start-GodotStep -Label "validate_data" -ArgString "--headless --path `"$ProjectRoot`" --script res://tools/validate_data.gd" -StepTimeoutSec $valT)
}
if ($runTests) {
    $userArgs = @()
    if ($HasSuite) { $userArgs += "--suite=$Suite" }
    elseif ($Mode -eq "fast") { $userArgs += "--fast" }
    $extraArgStr = if ($userArgs.Count -gt 0) { " -- " + ($userArgs -join " ") } else { "" }
    $testT = if ($TimeoutSec -gt 0) { $TimeoutSec } elseif ($HasSuite) { 90 } elseif ($Mode -eq "fast") { 120 } else { 240 }
    $parallelJobs += (Start-GodotStep -Label "test_runner" -ArgString "--headless --path `"$ProjectRoot`" --fixed-fps 60 res://tools/tests/test_runner.tscn$extraArgStr" -StepTimeoutSec $testT)
}
$parResults = if ($parallelJobs.Count -gt 0) { Wait-GodotJobs -Jobs $parallelJobs } else { @{} }

Write-Host ""
Write-Host "[STEP 3/5] Resource validation (tools/validate_data.gd)..."
if (-not $runValidate) {
    Write-Host "  [SKIP] -Suite mode"
}
else {
    $resVal = $parResults["validate_data"]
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
# [4/5] Standalone parse & smoke (full / -StandaloneSmoke only; fast uses inline scene_smoke)
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[STEP 4/5] Standalone parse & smoke (game.tscn / main_menu.tscn)..."
if (-not $runStandaloneSmoke) {
    $why = if ($SkipSmoke) { "-SkipSmoke set" } elseif ($HasSuite) { "-Suite mode" } else { "inline scene_smoke runs inside test_runner (use -StandaloneSmoke to force)" }
    Write-Host "  [SKIP] $why"
}
else {
    $smokeFail = 0
    $smkT = if ($TimeoutSec -gt 0) { $TimeoutSec } else { 45 }
    $smkJobs = @(
        (Start-GodotStep -Label "parse_game" -ArgString "--headless --quit --path `"$ProjectRoot`" res://scenes/game.tscn" -StepTimeoutSec $smkT),
        (Start-GodotStep -Label "smoke_menu" -ArgString "--headless --quit-after 30 --path `"$ProjectRoot`" res://scenes/main_menu.tscn" -StepTimeoutSec $smkT)
    )
    $smkRes = Wait-GodotJobs -Jobs $smkJobs
    $resGame = $smkRes["parse_game"]
    if ($resGame.TimedOut -or $resGame.ExitCode -ne 0 -or $resGame.ErrorLines.Count -gt 0) {
        Write-Host "  [FAIL] scenes/game.tscn parse failed (exit=$($resGame.ExitCode), errors=$($resGame.ErrorLines.Count), $($resGame.ElapsedSec)s)"
        Show-StepErrors -Result $resGame
        $smokeFail++
    }
    else {
        Write-Host "  [PASS] scenes/game.tscn parse clean ($($resGame.ElapsedSec)s)"
    }
    $resMenu = $smkRes["smoke_menu"]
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

Write-Host ""
Write-Host "[STEP 5/5] Headless test suite (tools/tests/test_runner.tscn)..."
if (-not $runTests) {
    Write-Host "  [SKIP] -SkipTests set"
}
else {
    $resTest = $parResults["test_runner"]
    $failMatches = @($resTest.Stdout -split "`r?`n" | Where-Object { $_ -match '\[FAIL\]' })
    $summaryLines = @($resTest.Stdout -split "`r?`n" | Where-Object { $_ -match '\[TIMING\]|PASS|FAIL|===|总计|通过|失败' } | Select-Object -Last 8)

    if ($resTest.TimedOut -or $resTest.ExitCode -ne 0 -or $failMatches.Count -gt 0 -or $resTest.ErrorLines.Count -gt 0) {
        Write-Host "  [FAIL] test_runner.tscn failed (exit=$($resTest.ExitCode), fail_lines=$($failMatches.Count), stderr_errors=$($resTest.ErrorLines.Count), $($resTest.ElapsedSec)s)"
        $failMatches | Select-Object -First 30 | ForEach-Object { Write-Host "       $_" }
        $resTest.Stdout -split "`r?`n" | Where-Object { $_ -match '\[TIMING\]' } | ForEach-Object { Write-Host "       $_" }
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

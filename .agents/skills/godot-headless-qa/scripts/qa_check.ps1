[CmdletBinding()]
param(
    [string]$GodotBin = "",
    [switch]$SkipImport,
    [switch]$SkipSmoke,
    [switch]$SkipTests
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
        [string]$ArgString
    )
    $uid = [System.Guid]::NewGuid().ToString("N")
    $outFile = Join-Path $env:TEMP "pvz_qa_out_$uid.log"
    $errFile = Join-Path $env:TEMP "pvz_qa_err_$uid.log"
    try {
        $proc = Start-Process -FilePath $GodotExe `
            -ArgumentList $ArgString `
            -WorkingDirectory $ProjectRoot `
            -NoNewWindow -Wait -PassThru `
            -RedirectStandardOutput $outFile `
            -RedirectStandardError $errFile

        $stdoutText = if (Test-Path $outFile) { [System.IO.File]::ReadAllText($outFile, [System.Text.Encoding]::UTF8) } else { "" }
        $stderrText = if (Test-Path $errFile) { [System.IO.File]::ReadAllText($errFile, [System.Text.Encoding]::UTF8) } else { "" }

        $errLines = @()
        if ($stderrText -match $ErrorPattern) {
            $errLines += ($stderrText -split "`r?`n" | Where-Object { $_ -match $ErrorPattern -or $_ -match '^\s+at:' })
        }

        return [PSCustomObject]@{
            Label      = $Label
            ExitCode   = $proc.ExitCode
            Stdout     = $stdoutText
            Stderr     = $stderrText
            ErrorLines = $errLines
        }
    }
    finally {
        if (Test-Path $outFile) { Remove-Item $outFile -Force -ErrorAction SilentlyContinue }
        if (Test-Path $errFile) { Remove-Item $errFile -Force -ErrorAction SilentlyContinue }
    }
}

function Show-StepErrors {
    param([object]$Result)
    if ($Result.ErrorLines.Count -gt 0) {
        $Result.ErrorLines | Select-Object -First 15 | ForEach-Object { Write-Host "       $_" }
    }
    elseif (-not [string]::IsNullOrWhiteSpace($Result.Stderr)) {
        ($Result.Stderr -split "`r?`n" | Where-Object { $_.Trim() -ne "" } | Select-Object -First 15) | ForEach-Object {
            Write-Host "       $_"
        }
    }
}

$FailedSteps = 0

Write-Host "========================================"
Write-Host " pvz_rouge - Headless QA Check"
Write-Host " Root : $ProjectRoot"
Write-Host " Godot: $GodotExe"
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
# [2/5] Headless import
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[STEP 2/5] Headless --import..."
if ($SkipImport) {
    Write-Host "  [SKIP] -SkipImport set"
}
else {
    $res = Invoke-GodotStep -Label "import" -ArgString "--headless --import --path `"$ProjectRoot`""
    if ($res.ExitCode -ne 0 -or $res.ErrorLines.Count -gt 0) {
        Write-Host "  [FAIL] Headless import failed (exit=$($res.ExitCode), errors=$($res.ErrorLines.Count))"
        Show-StepErrors -Result $res
        $FailedSteps++
    }
    else {
        Write-Host "  [PASS] Headless import clean (exit=0, 0 errors)"
    }
}

# ---------------------------------------------------------------------------
# [3/5] Data integrity validation
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[STEP 3/5] Resource validation (tools/validate_data.gd)..."
$resVal = Invoke-GodotStep -Label "validate_data" -ArgString "--headless --path `"$ProjectRoot`" --script res://tools/validate_data.gd"
$valPass = ($resVal.ExitCode -eq 0) -and ($resVal.Stdout -match '\[validate_data\] PASS') -and ($resVal.ErrorLines.Count -eq 0)
if (-not $valPass) {
    Write-Host "  [FAIL] validate_data.gd failed (exit=$($resVal.ExitCode), errors=$($resVal.ErrorLines.Count))"
    ($resVal.Stdout -split "`r?`n" | Where-Object { $_ -match 'FAIL|ERROR' } | Select-Object -First 15) | ForEach-Object {
        Write-Host "       $_"
    }
    Show-StepErrors -Result $resVal
    $FailedSteps++
}
else {
    Write-Host "  [PASS] validate_data.gd passed with 0 errors"
}

# ---------------------------------------------------------------------------
# [4/5] Headless parse & smoke
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[STEP 4/5] Headless parse & smoke (game.tscn / main_menu.tscn)..."
if ($SkipSmoke) {
    Write-Host "  [SKIP] -SkipSmoke set"
}
else {
    $smokeFail = 0
    $resGame = Invoke-GodotStep -Label "parse_game" -ArgString "--headless --quit --path `"$ProjectRoot`" res://scenes/game.tscn"
    if ($resGame.ExitCode -ne 0 -or $resGame.ErrorLines.Count -gt 0) {
        Write-Host "  [FAIL] scenes/game.tscn parse failed (exit=$($resGame.ExitCode), errors=$($resGame.ErrorLines.Count))"
        Show-StepErrors -Result $resGame
        $smokeFail++
    }
    else {
        Write-Host "  [PASS] scenes/game.tscn parse clean"
    }

    $resMenu = Invoke-GodotStep -Label "smoke_menu" -ArgString "--headless --quit-after 180 --path `"$ProjectRoot`" res://scenes/main_menu.tscn"
    if ($resMenu.ExitCode -ne 0 -or $resMenu.ErrorLines.Count -gt 0) {
        Write-Host "  [FAIL] scenes/main_menu.tscn smoke failed (exit=$($resMenu.ExitCode), errors=$($resMenu.ErrorLines.Count))"
        Show-StepErrors -Result $resMenu
        $smokeFail++
    }
    else {
        Write-Host "  [PASS] scenes/main_menu.tscn 180-frame smoke clean"
    }
    if ($smokeFail -gt 0) { $FailedSteps++ }
}

# ---------------------------------------------------------------------------
# [5/5] Full headless test suite
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[STEP 5/5] Full test suite (tools/tests/test_runner.tscn)..."
if ($SkipTests) {
    Write-Host "  [SKIP] -SkipTests set"
}
else {
    $resTest = Invoke-GodotStep -Label "test_runner" -ArgString "--headless --path `"$ProjectRoot`" --fixed-fps 60 res://tools/tests/test_runner.tscn"
    $failMatches = @($resTest.Stdout -split "`r?`n" | Where-Object { $_ -match '\[FAIL\]' })
    $summaryLines = @($resTest.Stdout -split "`r?`n" | Where-Object { $_ -match 'PASS|FAIL|===|总计|通过|失败' } | Select-Object -Last 6)

    if ($resTest.ExitCode -ne 0 -or $failMatches.Count -gt 0 -or $resTest.ErrorLines.Count -gt 0) {
        Write-Host "  [FAIL] test_runner.tscn failed (exit=$($resTest.ExitCode), fail_lines=$($failMatches.Count), stderr_errors=$($resTest.ErrorLines.Count))"
        $failMatches | Select-Object -First 15 | ForEach-Object { Write-Host "       $_" }
        Show-StepErrors -Result $resTest
        $FailedSteps++
    }
    else {
        Write-Host "  [PASS] test_runner.tscn passed (exit=0, 0 FAIL, 0 stderr errors/leaks)"
        $summaryLines | ForEach-Object { Write-Host "         $_" }
    }
}

Write-Host ""
Write-Host "========================================"
if ($FailedSteps -gt 0) {
    Write-Host " RESULT: FAIL ($FailedSteps failed step(s))"
    Write-Host "========================================"
    exit 1
}
else {
    Write-Host " RESULT: PASS"
    Write-Host "========================================"
    exit 0
}

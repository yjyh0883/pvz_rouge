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

$ProjectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Target = Join-Path $ProjectRoot ".agents\skills\pvz-android-artboard\scripts\run_android_board.ps1"
& $Target @PSBoundParameters
exit $LASTEXITCODE

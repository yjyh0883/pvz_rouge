# 特色扩展内容包 V1（FEATURED_CONTENT_PACK_V1）贴图/卡面入库处理脚本
# 输入：tmp/素材合集/featured_pack_v1/raw/*.png （1536² 实底原图）
# 输出：assets/plants/<id>/...、assets/items/generated/<id>.png、assets/cards/card_<id>.png、assets/zombies/<id>/walk[_alt]/frame_00.png
# 用法：pwsh -NoProfile -ExecutionPolicy Bypass -File tools/featured_pack_art_pipeline.ps1 [-Group all|items|plants|zombies|cards]
param([ValidateSet("all", "items", "plants", "zombies", "cards")][string]$Group = "all")
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
$base = Join-Path $root "tmp\素材合集\featured_pack_v1"
$raw = Join-Path $base "raw"
$trim = Join-Path $base "trim"
New-Item -ItemType Directory -Force -Path $trim | Out-Null

$dir = Split-Path ([System.Drawing.Bitmap].Assembly.Location)
$refs = @(
    "$dir\System.Drawing.Common.dll", "$dir\System.Drawing.Primitives.dll",
    "$dir\System.Private.Windows.Core.dll", "$dir\System.Private.Windows.GdiPlus.dll",
    "System.Runtime", "System.Collections", "System.IO.FileSystem", "System.Linq", "System.Console", "netstandard"
)
Add-Type -Path (Join-Path $PSScriptRoot "FeaturedArtProc.cs") -ReferencedAssemblies $refs

function EnsureDir([string]$path) {
    $d = Split-Path -Parent $path
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
}

# name, mode(0白底/1品红底), tol, minPunch, maxPunch, canvasW, canvasH, maxW, maxH, anchor(0居中/1底中), dstRel
$sprites = @(
    @{ n="item_pocket_sundial";              mode=0; tol=236; minP=5000;  maxP=100000; cw=128; ch=128; mw=112; mh=112; a=0; dst="assets\items\generated\pocket_sundial.png" },
    @{ n="item_steady_gloves";               mode=0; tol=236; minP=-1;    maxP=-1;     cw=128; ch=128; mw=112; mh=112; a=0; dst="assets\items\generated\steady_gloves.png" },
    @{ n="item_blood_petal_brooch";          mode=0; tol=236; minP=-1;    maxP=-1;     cw=128; ch=128; mw=112; mh=112; a=0; dst="assets\items\generated\blood_petal_brooch.png" },
    @{ n="item_prism_monocle";               mode=0; tol=236; minP=200;   maxP=0;      cw=128; ch=128; mw=112; mh=112; a=0; dst="assets\items\generated\prism_monocle.png"; right=1 },
    @{ n="item_monsoon_conch";               mode=0; tol=236; minP=-1;    maxP=-1;     cw=128; ch=128; mw=112; mh=112; a=0; dst="assets\items\generated\monsoon_conch.png" },
    @{ n="item_hourglass_bell";              mode=0; tol=236; minP=5000;  maxP=100000; cw=128; ch=128; mw=112; mh=112; a=0; dst="assets\items\generated\hourglass_bell.png" },

    @{ n="plant_sundial_bloom_day";          mode=0; tol=236; minP=-1;    maxP=-1;     cw=80;  ch=80;  mw=74;  mh=72;  a=1; dst="assets\plants\sundial_bloom\frame_00.png" },
    @{ n="plant_sundial_bloom_night";        mode=0; tol=236; minP=-1;    maxP=-1;     cw=80;  ch=80;  mw=74;  mh=72;  a=1; dst="assets\plants\sundial_bloom\night\frame_00.png" },
    @{ n="plant_tidal_snapper";              mode=0; tol=236; minP=-1;    maxP=-1;     cw=88;  ch=80;  mw=84;  mh=74;  a=1; dst="assets\plants\tidal_snapper\frame_00.png" },
    @{ n="plant_prismatic_reed";             mode=0; tol=236; minP=-1;    maxP=-1;     cw=110; ch=150; mw=102; mh=142; a=1; dst="assets\plants\prismatic_reed\frame_00.png" },
    @{ n="plant_thorn_shell_intact";         mode=0; tol=236; minP=10000; maxP=100000; cw=80;  ch=80;  mw=74;  mh=72;  a=1; dst="assets\plants\thorn_shell\frame_00.png" },
    @{ n="plant_thorn_shell_cracked";        mode=0; tol=236; minP=10000; maxP=100000; cw=80;  ch=80;  mw=74;  mh=72;  a=1; dst="assets\plants\thorn_shell\cracked1\frame_00.png" },
    @{ n="plant_time_mushroom";              mode=0; tol=236; minP=-1;    maxP=-1;     cw=80;  ch=104; mw=74;  mh=96;  a=1; dst="assets\plants\time_mushroom\frame_00.png" },

    @{ n="zombie_clockwork_pendulum_armored"; mode=0; tol=236; minP=-1;   maxP=-1;     cw=150; ch=160; mw=138; mh=148; a=1; dst="assets\zombies\clockwork_pendulum\walk\frame_00.png" },
    @{ n="zombie_clockwork_pendulum_bare";    mode=0; tol=236; minP=-1;   maxP=-1;     cw=150; ch=160; mw=138; mh=148; a=1; dst="assets\zombies\clockwork_pendulum\walk_alt\frame_00.png" },
    @{ n="zombie_heat_mirage_vendor_cart";    mode=0; tol=236; minP=-1;   maxP=-1;     cw=190; ch=160; mw=180; mh=148; a=1; dst="assets\zombies\heat_mirage_vendor\walk\frame_00.png" },
    @{ n="zombie_heat_mirage_vendor_broken";  mode=0; tol=236; minP=-1;   maxP=-1;     cw=190; ch=160; mw=180; mh=148; a=1; dst="assets\zombies\heat_mirage_vendor\walk_alt\frame_00.png" },
    @{ n="zombie_fog_bell_ringer_lantern";    mode=0; tol=236; minP=-1;   maxP=-1;     cw=150; ch=160; mw=138; mh=148; a=1; dst="assets\zombies\fog_bell_ringer\walk\frame_00.png" },
    @{ n="zombie_fog_bell_ringer_panic";      mode=0; tol=236; minP=-1;   maxP=-1;     cw=150; ch=160; mw=138; mh=148; a=1; dst="assets\zombies\fog_bell_ringer\walk_alt\frame_00.png" },
    @{ n="zombie_frost_breather_chef_pot";    mode=1; tol=0;   minP=-1;   maxP=-1;     cw=160; ch=160; mw=150; mh=148; a=1; dst="assets\zombies\frost_breather_chef\walk\frame_00.png" },
    @{ n="zombie_frost_breather_chef_cracked";mode=1; tol=0;   minP=-1;   maxP=-1;     cw=160; ch=160; mw=150; mh=148; a=1; dst="assets\zombies\frost_breather_chef\walk_alt\frame_00.png" }
)

foreach ($s in $sprites) {
    $grp = if ($s.n.StartsWith("item_")) { "items" } elseif ($s.n.StartsWith("plant_")) { "plants" } else { "zombies" }
    if ($Group -ne "all" -and $Group -ne $grp) { continue }
    $src = Join-Path $raw ($s.n + ".png")
    $tmp = Join-Path $trim ($s.n + ".png")
    $dst = Join-Path $root $s.dst
    EnsureDir $dst
    Write-Host ("[sprite] " + $s.n)
    [FeaturedArtProc]::Cutout($src, $tmp, $s.mode, $s.tol, $s.minP, $s.maxP, $false, [bool]($s.ContainsKey("right") -and $s.right -eq 1))
    [FeaturedArtProc]::Place($tmp, $dst, $s.cw, $s.ch, $s.mw, $s.mh, $s.a)
}

$cards = @(
    @{ n="card_sundial_bloom";  dst="assets\cards\card_sundial_bloom.png" },
    @{ n="card_tidal_snapper";  dst="assets\cards\card_tidal_snapper.png" },
    @{ n="card_prismatic_reed"; dst="assets\cards\card_prismatic_reed.png" },
    @{ n="card_thorn_shell";    dst="assets\cards\card_thorn_shell.png" },
    @{ n="card_time_mushroom";  dst="assets\cards\card_time_mushroom.png" }
)
if ($Group -eq "all" -or $Group -eq "cards") {
foreach ($c in $cards) {
    $src = Join-Path $raw ($c.n + ".png")
    $dst = Join-Path $root $c.dst
    EnsureDir $dst
    Write-Host ("[card] " + $c.n)
    [FeaturedArtProc]::Card($src, $dst, 100, 140)
}
}
Write-Host "DONE ($Group)"
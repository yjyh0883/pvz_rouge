Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$srcDir = Join-Path $root "素材\pvz1.0汉化\images"
$assetsDir = Join-Path $root "assets"

function Copy-PvzAsset([string]$srcName, [string]$dstRel) {
    $src = Join-Path $srcDir $srcName
    if (-not (Test-Path $src)) { throw "Missing source: $src" }
    $dst = Join-Path $assetsDir $dstRel
    New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
    Copy-Item -Path $src -Destination $dst -Force
}

function Composite-PopcapMask([string]$rgbName, [string]$maskName, [string]$dstRel) {
    $rgbBmp = New-Object System.Drawing.Bitmap (Join-Path $srcDir $rgbName)
    $maskBmp = New-Object System.Drawing.Bitmap (Join-Path $srcDir $maskName)
    $w = $rgbBmp.Width; $h = $rgbBmp.Height
    $outBmp = New-Object System.Drawing.Bitmap $w, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $c = $rgbBmp.GetPixel($x, $y)
            $m = $maskBmp.GetPixel($x, $y)
            $a = [int][Math]::Round(0.299 * $m.R + 0.587 * $m.G + 0.114 * $m.B)
            $outBmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, $c.R, $c.G, $c.B))
        }
    }
    $rgbBmp.Dispose(); $maskBmp.Dispose()
    $dst = Join-Path $assetsDir $dstRel
    New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
    $outBmp.Save($dst, [System.Drawing.Imaging.ImageFormat]::Png)
    $outBmp.Dispose()
}

function Convert-WhiteInkToDarkAlpha([string]$srcName, [string]$dstRel) {
    $srcBmp = New-Object System.Drawing.Bitmap (Join-Path $srcDir $srcName)
    $w = $srcBmp.Width; $h = $srcBmp.Height
    $outBmp = New-Object System.Drawing.Bitmap $w, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $c = $srcBmp.GetPixel($x, $y)
            $lum = [double](0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B)
            $alpha = [int][Math]::Min(255, [Math]::Round($c.A * ($lum / 255.0)))
            $outBmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($alpha, 48, 28, 16))
        }
    }
    $srcBmp.Dispose()
    $dst = Join-Path $assetsDir $dstRel
    New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
    $outBmp.Save($dst, [System.Drawing.Imaging.ImageFormat]::Png)
    $outBmp.Dispose()
}

function Crop-SpriteCell([string]$srcName, [int]$x, [int]$y, [int]$w, [int]$h, [string]$dstRel) {
    $srcBmp = New-Object System.Drawing.Bitmap (Join-Path $srcDir $srcName)
    $cellBmp = New-Object System.Drawing.Bitmap $w, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($cellBmp)
    $g.DrawImage($srcBmp, (New-Object System.Drawing.Rectangle 0, 0, $w, $h), $x, $y, $w, $h, [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose(); $srcBmp.Dispose()
    $dst = Join-Path $assetsDir $dstRel
    New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
    $cellBmp.Save($dst, [System.Drawing.Imaging.ImageFormat]::Png)
    $cellBmp.Dispose()
}

# 1. Zen Garden tools & need bubbles
Copy-PvzAsset "WateringCan.png" "ui\zen_tools\watering_can.png"
Copy-PvzAsset "WateringCanGold.png" "ui\zen_tools\watering_can_gold.png"
Composite-PopcapMask "Zen_GoldToolReticle.png" "Zen_GoldToolReticle_.png" "ui\zen_tools\gold_reticle.png"
Copy-PvzAsset "Fertilizer.png" "ui\zen_tools\fertilizer.png"
Copy-PvzAsset "bug_spray.png" "ui\zen_tools\bug_spray.png"
Copy-PvzAsset "waterdrop.png" "ui\zen_tools\water_drop.png"
Copy-PvzAsset "waterparticle.png" "ui\zen_tools\water_particle.png"
Copy-PvzAsset "plantspeechbubble.png" "ui\zen_tools\speech_bubble.png"
Crop-SpriteCell "zen_need_icons.png" 0 0 30 30 "ui\zen_tools\need_fertilizer.png"
Crop-SpriteCell "zen_need_icons.png" 30 0 30 30 "ui\zen_tools\need_spray.png"
Crop-SpriteCell "zen_need_icons.png" 60 0 30 30 "ui\zen_tools\need_music.png"

# 2. Conveyor belt
Copy-PvzAsset "ConveyorBelt_backdrop.png" "ui\conveyor\belt_backdrop.png"
for ($i = 0; $i -lt 6; $i++) {
    Crop-SpriteCell "ConveyorBelt.png" 0 ($i * 16) 502 16 ("ui\conveyor\belt_frame_{0}.png" -f $i)
}

# 3. Pre-Boss Threat Note
Composite-PopcapMask "ZombieNote.jpg" "ZombieNote_.png" "ui\boss_note\zombie_note_bg.png"
Convert-WhiteInkToDarkAlpha "Zombiefinalnote.png" "ui\boss_note\zombie_final_ink.png"

Write-Output "Phase 2 PvZ assets extracted cleanly."

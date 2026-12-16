param(
	[string]$ScratchDir = "C:\Users\30679\.gemini\antigravity\brain\a3e9f47e-f449-4f9f-b391-cc1c593c0a72\scratch",
	[string]$OutDir = "d:\workspace\Godot\pvz_rouge\assets\ui\map_nodes\sts",
	[string]$PreviewPath = "C:\Users\30679\.gemini\antigravity\brain\a3e9f47e-f449-4f9f-b391-cc1c593c0a72\sts_nodes_preview.png"
)

Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force $OutDir | Out-Null

function Process-Quadrant {
	param(
		[System.Drawing.Bitmap]$SrcBmp,
		[System.Drawing.Rectangle]$Rect,
		[int]$TargetSize,
		[string]$OutPath
	)
	$qw = $Rect.Width
	$qh = $Rect.Height
	$qBmp = New-Object System.Drawing.Bitmap($qw, $qh, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
	$g0 = [System.Drawing.Graphics]::FromImage($qBmp)
	$g0.DrawImage($SrcBmp, (New-Object System.Drawing.Rectangle(0, 0, $qw, $qh)), $Rect, [System.Drawing.GraphicsUnit]::Pixel)
	$g0.Dispose()

	$bd = $qBmp.LockBits((New-Object System.Drawing.Rectangle(0, 0, $qw, $qh)), [System.Drawing.Imaging.ImageLockMode]::ReadWrite, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
	$len = [Math]::Abs($bd.Stride) * $qh
	$bytes = New-Object byte[] $len
	[System.Runtime.InteropServices.Marshal]::Copy($bd.Scan0, $bytes, 0, $len)
	$stride = $bd.Stride

	$visited = New-Object bool[] ($qw * $qh)
	$qx = New-Object System.Collections.Generic.Queue[int]

	$isBg = {
		param([int]$px, [int]$py)
		$off = $py * $stride + $px * 4
		$b = $bytes[$off]; $g = $bytes[$off + 1]; $r = $bytes[$off + 2]
		if ($r -ge 228 -and $g -ge 228 -and $b -ge 228) {
			$mx = [Math]::Max($r, [Math]::Max($g, $b))
			$mn = [Math]::Min($r, [Math]::Min($g, $b))
			return ($mx - $mn) -le 26
		}
		return $false
	}

	for ($x = 0; $x -lt $qw; $x++) {
		foreach ($y in @(0, ($qh - 1))) {
			$idx = $y * $qw + $x
			if (-not $visited[$idx] -and (& $isBg $x $y)) {
				$visited[$idx] = $true
				$qx.Enqueue($idx)
			}
		}
	}
	for ($y = 0; $y -lt $qh; $y++) {
		foreach ($x in @(0, ($qw - 1))) {
			$idx = $y * $qw + $x
			if (-not $visited[$idx] -and (& $isBg $x $y)) {
				$visited[$idx] = $true
				$qx.Enqueue($idx)
			}
		}
	}

	while ($qx.Count -gt 0) {
		$cur = $qx.Dequeue()
		$cx = $cur % $qw
		$cy = [int](($cur - $cx) / $qw)
		$off = $cy * $stride + $cx * 4
		$bytes[$off + 3] = 0

		if ($cx -gt 0) {
			$nIdx = $cur - 1
			if (-not $visited[$nIdx] -and (& $isBg ($cx - 1) $cy)) { $visited[$nIdx] = $true; $qx.Enqueue($nIdx) }
		}
		if ($cx -lt ($qw - 1)) {
			$nIdx = $cur + 1
			if (-not $visited[$nIdx] -and (& $isBg ($cx + 1) $cy)) { $visited[$nIdx] = $true; $qx.Enqueue($nIdx) }
		}
		if ($cy -gt 0) {
			$nIdx = $cur - $qw
			if (-not $visited[$nIdx] -and (& $isBg $cx ($cy - 1))) { $visited[$nIdx] = $true; $qx.Enqueue($nIdx) }
		}
		if ($cy -lt ($qh - 1)) {
			$nIdx = $cur + $qw
			if (-not $visited[$nIdx] -and (& $isBg $cx ($cy + 1))) { $visited[$nIdx] = $true; $qx.Enqueue($nIdx) }
		}
	}

	# 2-pass halo de-fringe on border pixels touching transparent background
	for ($pass = 0; $pass -lt 2; $pass++) {
		$toSoften = New-Object System.Collections.Generic.List[int]
		for ($y = 1; $y -lt ($qh - 1); $y++) {
			for ($x = 1; $x -lt ($qw - 1); $x++) {
				$off = $y * $stride + $x * 4
				if ($bytes[$off + 3] -lt 16) { continue }
				$b = $bytes[$off]; $g = $bytes[$off + 1]; $r = $bytes[$off + 2]
				$lum = ($r + $g + $b) / 3.0
				$mx = [Math]::Max($r, [Math]::Max($g, $b))
				$mn = [Math]::Min($r, [Math]::Min($g, $b))
				if ($lum -lt 175 -or ($mx - $mn) -gt 34) { continue }
				$touchesZero = $false
				foreach ($dy in @(-1, 0, 1)) {
					foreach ($dx in @(-1, 0, 1)) {
						if ($dx -eq 0 -and $dy -eq 0) { continue }
						$nOff = ($y + $dy) * $stride + ($x + $dx) * 4
						if ($bytes[$nOff + 3] -eq 0) { $touchesZero = $true; break }
					}
					if ($touchesZero) { break }
				}
				if ($touchesZero) { $toSoften.Add($y * $qw + $x) }
			}
		}
		foreach ($idx in $toSoften) {
			$cx = $idx % $qw; $cy = [int](($idx - $cx) / $qw)
			$off = $cy * $stride + $cx * 4
			$lum = ($bytes[$off] + $bytes[$off + 1] + $bytes[$off + 2]) / 3.0
			if ($lum -ge 218) {
				$bytes[$off + 3] = 0
			} else {
				$fade = [Math]::Max(0.0, [Math]::Min(1.0, (222.0 - $lum) / 52.0))
				$bytes[$off + 3] = [byte][Math]::Round($bytes[$off + 3] * $fade * $fade)
				$bytes[$off] = [byte][Math]::Round($bytes[$off] * 0.42)
				$bytes[$off + 1] = [byte][Math]::Round($bytes[$off + 1] * 0.44)
				$bytes[$off + 2] = [byte][Math]::Round($bytes[$off + 2] * 0.48)
			}
		}
	}

	# Tight bounding box
	$minX = $qw; $minY = $qh; $maxX = -1; $maxY = -1
	for ($y = 0; $y -lt $qh; $y++) {
		for ($x = 0; $x -lt $qw; $x++) {
			$a = $bytes[$y * $stride + $x * 4 + 3]
			if ($a -gt 12) {
				if ($x -lt $minX) { $minX = $x }
				if ($x -gt $maxX) { $maxX = $x }
				if ($y -lt $minY) { $minY = $y }
				if ($y -gt $maxY) { $maxY = $y }
			}
		}
	}

	[System.Runtime.InteropServices.Marshal]::Copy($bytes, 0, $bd.Scan0, $len)
	$qBmp.UnlockBits($bd)

	$cw = [Math]::Max(1, $maxX - $minX + 1)
	$ch = [Math]::Max(1, $maxY - $minY + 1)
	$usable = [float]$TargetSize * 0.90
	$scale = [Math]::Min($usable / [float]$cw, $usable / [float]$ch)
	$dw = [float]$cw * $scale
	$dh = [float]$ch * $scale
	$dx = ([float]$TargetSize - $dw) * 0.5
	$dy = ([float]$TargetSize - $dh) * 0.5

	$outBmp = New-Object System.Drawing.Bitmap($TargetSize, $TargetSize, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
	$gOut = [System.Drawing.Graphics]::FromImage($outBmp)
	$gOut.Clear([System.Drawing.Color]::Transparent)
	$gOut.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
	$gOut.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
	$gOut.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
	$gOut.DrawImage($qBmp, (New-Object System.Drawing.RectangleF($dx, $dy, $dw, $dh)), (New-Object System.Drawing.RectangleF($minX, $minY, $cw, $ch)), [System.Drawing.GraphicsUnit]::Pixel)
	$gOut.Dispose()
	$outBmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
	$outBmp.Dispose()
	$qBmp.Dispose()
}

$sheet1 = New-Object System.Drawing.Bitmap((Join-Path $ScratchDir "sts_nodes_sheet1.jpg"))
$hw1 = [int]($sheet1.Width / 2); $hh1 = [int]($sheet1.Height / 2)
Process-Quadrant $sheet1 (New-Object System.Drawing.Rectangle(0, 0, $hw1, $hh1)) 128 (Join-Path $OutDir "node_start.png")
Process-Quadrant $sheet1 (New-Object System.Drawing.Rectangle($hw1, 0, ($sheet1.Width - $hw1), $hh1)) 128 (Join-Path $OutDir "node_battle.png")
Process-Quadrant $sheet1 (New-Object System.Drawing.Rectangle(0, $hh1, $hw1, ($sheet1.Height - $hh1))) 128 (Join-Path $OutDir "node_elite.png")
Process-Quadrant $sheet1 (New-Object System.Drawing.Rectangle($hw1, $hh1, ($sheet1.Width - $hw1), ($sheet1.Height - $hh1))) 160 (Join-Path $OutDir "node_boss.png")
$sheet1.Dispose()

$sheet2 = New-Object System.Drawing.Bitmap((Join-Path $ScratchDir "sts_nodes_sheet2.jpg"))
$hw2 = [int]($sheet2.Width / 2); $hh2 = [int]($sheet2.Height / 2)
Process-Quadrant $sheet2 (New-Object System.Drawing.Rectangle(0, 0, $hw2, $hh2)) 128 (Join-Path $OutDir "node_event.png")
Process-Quadrant $sheet2 (New-Object System.Drawing.Rectangle($hw2, 0, ($sheet2.Width - $hw2), $hh2)) 128 (Join-Path $OutDir "node_shop.png")
Process-Quadrant $sheet2 (New-Object System.Drawing.Rectangle(0, $hh2, $hw2, ($sheet2.Height - $hh2))) 128 (Join-Path $OutDir "node_treasure.png")
Process-Quadrant $sheet2 (New-Object System.Drawing.Rectangle($hw2, $hh2, ($sheet2.Width - $hw2), ($sheet2.Height - $hh2))) 128 (Join-Path $OutDir "node_rest.png")
$sheet2.Dispose()

# Build 4x2 dark-wood preview contact sheet for visual verification
$prevW = 680; $prevH = 360
$prev = New-Object System.Drawing.Bitmap($prevW, $prevH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$gp = [System.Drawing.Graphics]::FromImage($prev)
$gp.Clear([System.Drawing.Color]::FromArgb(255, 28, 22, 14))
$items = @("node_start.png","node_battle.png","node_elite.png","node_boss.png","node_event.png","node_shop.png","node_treasure.png","node_rest.png")
$labels = @("START","BATTLE","ELITE","BOSS","EVENT","SHOP","TREASURE","REST")
$font = New-Object System.Drawing.Font("Segoe UI", 11, [System.Drawing.FontStyle]::Bold)
$brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 240, 225, 175))
$cardBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 44, 34, 22))
$pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 140, 102, 48), 2)
for ($i = 0; $i -lt 8; $i++) {
	$col = $i % 4; $row = [int][Math]::Floor($i / 4)
	$cx = 16 + $col * 166; $cy = 16 + $row * 172
	$gp.FillRectangle($cardBrush, $cx, $cy, 150, 156)
	$gp.DrawRectangle($pen, $cx, $cy, 150, 156)
	$ic = New-Object System.Drawing.Bitmap((Join-Path $OutDir $items[$i]))
	$gp.DrawImage($ic, $cx + 19, $cy + 10, 112, 112)
	$ic.Dispose()
	$gp.DrawString($labels[$i], $font, $brush, $cx + 42, $cy + 128)
}
$gp.Dispose(); $font.Dispose(); $brush.Dispose(); $cardBrush.Dispose(); $pen.Dispose()
$prev.Save($PreviewPath, [System.Drawing.Imaging.ImageFormat]::Png)
$prev.Dispose()
Write-Output "Generated 8 PNG icons in $OutDir and preview at $PreviewPath"

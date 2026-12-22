<#
.SYNOPSIS
    pvz_rouge 配置驱动一键重新打包脚本 (Windows PowerShell 5.1)
.DESCRIPTION
    读取 build_config.json（支持命令行参数临时覆盖），自动完成：
      1) 图标转换与多尺寸 ICO 生成 (icon.png 256x256 + icon.ico 16~256)
      2) 同步 project.godot 的应用名/图标/版本号
      3) 生成/同步 export_presets.cfg（含 *.json 过滤与 Windows 资源元数据）
      4) 可选前置 QA (qa_check.ps1) 与 Godot 资源导入 (--import)
      5) 导出 Windows .exe（可选 rcedit 写入与 .zip 压缩包 + 无头冒烟验收）
#>
[CmdletBinding()]
param(
    [string]$ConfigPath = "build_config.json",
    [string]$Version = "",
    [string]$IconSource = "",
    [string]$OutputName = "",
    [switch]$RunQA,
    [switch]$SkipImport,
    [switch]$SkipSmoke,
    [switch]$CreateZip,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Write-Step([string]$Msg) {
    Write-Host "`n==> $Msg" -ForegroundColor Cyan
}

function Resolve-RelPath([string]$RawPath) {
    if ([string]::IsNullOrWhiteSpace($RawPath)) { return "" }
    if ([System.IO.Path]::IsPathRooted($RawPath)) { return $RawPath }
    return (Join-Path $Root $RawPath)
}

function Get-ConfigValue($Obj, [string]$Name, $Default) {
    if ($null -eq $Obj) { return $Default }
    $prop = $Obj.PSObject.Properties[$Name]
    if ($null -eq $prop) { return $Default }
    return $prop.Value
}

function Resolve-GodotBin([string]$CfgGodotBin) {
    $cands = @()
    if (-not [string]::IsNullOrWhiteSpace($CfgGodotBin)) { $cands += (Resolve-RelPath $CfgGodotBin) }
    if (-not [string]::IsNullOrWhiteSpace($env:GODOT_BIN)) { $cands += $env:GODOT_BIN }
    $cands += "D:\dev\godot\Godot_v4.7-stable_win64_console.exe"
    $cands += "D:\dev_sofeware\tools\godot4.7\Godot_v4.7.2-stable_win64_console.exe"
    foreach ($c in $cands) {
        if (-not [string]::IsNullOrWhiteSpace($c) -and (Test-Path $c)) {
            return (Resolve-Path $c).Path
        }
    }
    throw "未找到 Godot 4.7 控制台可执行文件，请在 build_config.json 设置 godot_bin 或设置环境变量 `$env:GODOT_BIN。"
}

function Resolve-RceditBin([string]$CfgRcedit) {
    $cands = @()
    if (-not [string]::IsNullOrWhiteSpace($CfgRcedit)) { $cands += (Resolve-RelPath $CfgRcedit) }
    $editorCfgs = Get-ChildItem -Path (Join-Path $env:APPDATA "Godot") -Filter "editor_settings-4*.tres" -ErrorAction SilentlyContinue
    foreach ($f in $editorCfgs) {
        $m = Select-String -Path $f.FullName -Pattern 'export/windows/rcedit\s*=\s*"([^"]+)"' | Select-Object -First 1
        if ($m -and $m.Matches.Count -gt 0) {
            $cands += $m.Matches[0].Groups[1].Value
        }
    }
    $cands += @(
        "D:\dev\tools\rcedit-x64.exe",
        "D:\dev_sofeware\tools\rcedit-x64.exe",
        (Join-Path $Root "tools\rcedit-x64.exe")
    )
    foreach ($c in $cands) {
        if (-not [string]::IsNullOrWhiteSpace($c) -and (Test-Path $c)) {
            return (Resolve-Path $c).Path
        }
    }
    return ""
}

function Normalize-FileVersion([string]$VerStr, [string]$ExplicitFileVer) {
    $src = if (-not [string]::IsNullOrWhiteSpace($ExplicitFileVer)) { $ExplicitFileVer.Trim() } else { $VerStr.Trim() }
    $src = $src.TrimStart("v", "V")
    $nums = @()
    foreach ($part in ($src -split "\.")) {
        $clean = ($part -replace "[^\d]", "")
        if ($clean -eq "") { $clean = "0" }
        $nums += [int]$clean
    }
    while ($nums.Count -lt 4) { $nums += 0 }
    if ($nums.Count -gt 4) { $nums = $nums[0..3] }
    return ($nums -join ".")
}

function New-SquareResizedBitmap([System.Drawing.Image]$SrcImg, [int]$Size) {
    $side = [Math]::Min($SrcImg.Width, $SrcImg.Height)
    $sx = [int](($SrcImg.Width - $side) / 2)
    $sy = [int](($SrcImg.Height - $side) / 2)
    $bmp = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.Clear([System.Drawing.Color]::Transparent)
        $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
        $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $destRect = New-Object System.Drawing.Rectangle(0, 0, $Size, $Size)
        $g.DrawImage($SrcImg, $destRect, $sx, $sy, $side, $side, [System.Drawing.GraphicsUnit]::Pixel)
    } finally {
        $g.Dispose()
    }
    return $bmp
}

function Write-MultiSizeIco([System.Drawing.Image]$SrcImg, [string]$OutIcoPath) {
    $sizes = @(16, 32, 48, 64, 128, 256)
    $pngBlobs = New-Object System.Collections.Generic.List[byte[]]
    foreach ($sz in $sizes) {
        $bmp = New-SquareResizedBitmap -SrcImg $SrcImg -Size $sz
        $ms = New-Object System.IO.MemoryStream
        try {
            $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
            $pngBlobs.Add($ms.ToArray())
        } finally {
            $ms.Dispose()
            $bmp.Dispose()
        }
    }

    $fs = [System.IO.File]::Open($OutIcoPath, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write)
    $bw = New-Object System.IO.BinaryWriter($fs)
    try {
        # ICONDIR header (6 bytes)
        $bw.Write([uint16]0)
        $bw.Write([uint16]1)
        $bw.Write([uint16]$sizes.Count)

        $offset = 6 + (16 * $sizes.Count)
        for ($i = 0; $i -lt $sizes.Count; $i++) {
            $sz = $sizes[$i]
            $blob = $pngBlobs[$i]
            $wByte = [byte]$(if ($sz -ge 256) { 0 } else { $sz })
            $bw.Write($wByte)
            $bw.Write($wByte)
            $bw.Write([byte]0)
            $bw.Write([byte]0)
            $bw.Write([uint16]1)
            $bw.Write([uint16]32)
            $bw.Write([uint32]$blob.Length)
            $bw.Write([uint32]$offset)
            $offset += $blob.Length
        }
        foreach ($blob in $pngBlobs) {
            $bw.Write($blob)
        }
    } finally {
        $bw.Dispose()
        $fs.Dispose()
    }
}

function Convert-IconAssets([string]$SrcPath, [bool]$IsDryRun) {
    $destPng = Join-Path $Root "icon.png"
    $destIco = Join-Path $Root "icon.ico"
    if ([string]::IsNullOrWhiteSpace($SrcPath)) {
        Write-Host "  [ICON] 未指定 icon_source，保留现有 icon.png / icon.ico"
        return
    }
    $resolvedSrc = Resolve-RelPath $SrcPath
    if (-not (Test-Path $resolvedSrc)) {
        throw "图标源文件不存在: $resolvedSrc"
    }
    $resolvedFull = (Resolve-Path $resolvedSrc).Path
    $ext = [System.IO.Path]::GetExtension($resolvedFull).ToLowerInvariant()
    Write-Host "  [ICON] 源文件: $resolvedFull"
    if ($IsDryRun) {
        if ($ext -eq ".ico") {
            Write-Host "  [DRY-RUN] 将复制 .ico 至 $destIco"
        } else {
            Write-Host "  [DRY-RUN] 将生成 256x256 icon.png 与多尺寸(16~256) icon.ico"
        }
        return
    }

    if ($ext -eq ".ico") {
        if ($resolvedFull -ne $destIco) {
            Copy-Item -Path $resolvedFull -Destination $destIco -Force
        }
        return
    }

    Add-Type -AssemblyName System.Drawing
    $img = [System.Drawing.Image]::FromFile($resolvedFull)
    try {
        $isRootIconPng = ($resolvedFull.ToLowerInvariant() -eq $destPng.ToLowerInvariant())
        if (-not $isRootIconPng) {
            $pngBmp = New-SquareResizedBitmap -SrcImg $img -Size 256
            try {
                $pngBmp.Save($destPng, [System.Drawing.Imaging.ImageFormat]::Png)
            } finally {
                $pngBmp.Dispose()
            }
        }
        Write-MultiSizeIco -SrcImg $img -OutIcoPath $destIco
        Write-Host "  [ICON] 已生成 icon.png (256x256) 与 icon.ico (16/32/48/64/128/256)" -ForegroundColor Green
    } finally {
        $img.Dispose()
    }
}

function Sync-ProjectGodot([string]$AppName, [string]$AppVersion, [bool]$IsDryRun) {
    $pgPath = Join-Path $Root "project.godot"
    $lines = [System.Collections.Generic.List[string]](Get-Content -Path $pgPath -Encoding UTF8)
    $inApp = $false
    $appEndIdx = $lines.Count
    $idxName = -1; $idxVer = -1; $idxIcon = -1

    for ($i = 0; $i -lt $lines.Count; $i++) {
        $trim = $lines[$i].Trim()
        if ($trim -match '^\[(.+)\]$') {
            if ($inApp) {
                $appEndIdx = $i
                break
            }
            $inApp = ($Matches[1] -eq "application")
            continue
        }
        if ($inApp) {
            if ($trim -match '^config/name=') { $idxName = $i }
            elseif ($trim -match '^config/version=') { $idxVer = $i }
            elseif ($trim -match '^config/icon=') { $idxIcon = $i }
        }
    }

    if ($idxName -ge 0) { $lines[$idxName] = ('config/name="{0}"' -f $AppName) }
    if ($idxIcon -ge 0) { $lines[$idxIcon] = 'config/icon="res://icon.png"' }
    $verLine = ('config/version="{0}"' -f $AppVersion)
    if ($idxVer -ge 0) {
        $lines[$idxVer] = $verLine
    } else {
        $insertAt = if ($idxName -ge 0) { $idxName + 1 } else { $appEndIdx }
        $lines.Insert($insertAt, $verLine)
    }

    if ($IsDryRun) {
        Write-Host "  [DRY-RUN] project.godot -> name=$AppName, version=$AppVersion"
        return
    }
    [System.IO.File]::WriteAllLines($pgPath, $lines.ToArray(), $Utf8NoBom)
    Write-Host "  [META] 已同步 project.godot (name=$AppName, version=$AppVersion)" -ForegroundColor Green
}

function Sync-ExportPresets($Cfg, [string]$OutRelPath, [string]$FileVer, [bool]$IsDryRun) {
    $epPath = Join-Path $Root "export_presets.cfg"
    $presetName = [string](Get-ConfigValue $Cfg "preset_name" "Windows Desktop")
    $includeFilter = [string](Get-ConfigValue $Cfg "include_filter" "*.json")
    $excludeFilter = [string](Get-ConfigValue $Cfg "exclude_filter" "tools/*,docs/*,.agents/*,_tmp_preview/*,tmp/*,素材/*,assets/generated_raw/*,build_config.json,build/*")
    $embedPck = if ([bool](Get-ConfigValue $Cfg "embed_pck" $true)) { "true" } else { "false" }
    $productName = [string](Get-ConfigValue $Cfg "product_name" "PVZ Roguelike")
    $companyName = [string](Get-ConfigValue $Cfg "company_name" "pvz_rouge")
    $fileDesc = [string](Get-ConfigValue $Cfg "file_description" "植物大战僵尸 · 肉鸽模式")
    $copyright = [string](Get-ConfigValue $Cfg "copyright" "")

    $iconRes = if (Test-Path (Join-Path $Root "icon.ico")) { "res://icon.ico" } else { "" }
    $outPosix = $OutRelPath.Replace("\", "/")

    $content = @"
[preset.0]

name="$presetName"
platform="Windows Desktop"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="$includeFilter"
exclude_filter="$excludeFilter"
export_path="$outPosix"
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=0
binary_format/embed_pck=$embedPck
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
shader_baker/enabled=false
binary_format/architecture="x86_64"
codesign/enable=false
codesign/timestamp=true
codesign/timestamp_server_url=""
codesign/digest_algorithm=1
codesign/description=""
codesign/custom_options=PackedStringArray()
application/modify_resources=true
application/icon="$iconRes"
application/console_wrapper_icon="$iconRes"
application/icon_interpolation=4
application/file_version="$FileVer"
application/product_version="$FileVer"
application/company_name="$companyName"
application/product_name="$productName"
application/file_description="$fileDesc"
application/copyright="$copyright"
application/trademarks=""
application/export_angle=0
application/export_d3d12=0
application/d3d12_agility_sdk_multiarch=true
ssh_remote_deploy/enabled=false

[preset.1]

name="Android"
platform="Android"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="$includeFilter"
exclude_filter="$excludeFilter"
export_path="build/android/pvz_rouge_android15.apk"
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.1.options]

custom_template/debug=""
custom_template/release=""
gradle_build/use_gradle_build=true
gradle_build/export_format=0
gradle_build/min_sdk="26"
gradle_build/target_sdk="35"
architectures/armeabi-v7a=false
architectures/arm64-v8a=true
architectures/x86=false
architectures/x86_64=false
texture_format/s3tc_bptc=false
texture_format/etc2_astc=true
screen/orientation=0
screen/immersive_mode=true
screen/edge_to_edge=true
screen/support_small=true
screen/support_normal=true
screen/support_large=true
screen/support_xlarge=true
package/unique_name="com.pvzrouge.tower"
package/name="植物大战僵尸爬塔版"
version/code=7
version/name="$effVersion"
launcher_icons/main_192x192="res://icon.png"
permissions/access_network_state=false
permissions/internet=false
"@

    if ($IsDryRun) {
        Write-Host "  [DRY-RUN] export_presets.cfg -> out=$outPosix, ver=$FileVer, icon=$iconRes"
        return
    }
    [System.IO.File]::WriteAllText($epPath, $content, $Utf8NoBom)
    Write-Host "  [META] 已更新 export_presets.cfg (out=$outPosix, ver=$FileVer)" -ForegroundColor Green
}

# ==============================================================================
# 主流程
# ==============================================================================
$cfgFullPath = Resolve-RelPath $ConfigPath
if (-not (Test-Path $cfgFullPath)) {
    throw "打包配置文件不存在: $cfgFullPath"
}
$cfg = (Get-Content -Path $cfgFullPath -Raw -Encoding UTF8) | ConvertFrom-Json

$effVersion = if (-not [string]::IsNullOrWhiteSpace($Version)) { $Version.Trim() } else { [string](Get-ConfigValue $cfg "version" "0.7.0") }
$effFileVer = Normalize-FileVersion -VerStr $effVersion -ExplicitFileVer ([string](Get-ConfigValue $cfg "file_version" ""))
$effIcon = if (-not [string]::IsNullOrWhiteSpace($IconSource)) { $IconSource } else { [string](Get-ConfigValue $cfg "icon_source" "icon.png") }
$effAppName = [string](Get-ConfigValue $cfg "app_name" "PVZ_Roguelike")
$effOutDir = [string](Get-ConfigValue $cfg "output_dir" "build/windows")
$effOutName = if (-not [string]::IsNullOrWhiteSpace($OutputName)) { $OutputName } else { [string](Get-ConfigValue $cfg "output_name" "pvz_rouge.exe") }
$appendVer = [bool](Get-ConfigValue $cfg "append_version_to_exe" $false)
if ($appendVer -and [string]::IsNullOrWhiteSpace($OutputName)) {
    $stem = [System.IO.Path]::GetFileNameWithoutExtension($effOutName)
    $ext = [System.IO.Path]::GetExtension($effOutName)
    $effOutName = "{0}_v{1}{2}" -f $stem, $effVersion.TrimStart("v", "V"), $ext
}

$outRelPath = (Join-Path $effOutDir $effOutName).Replace("\", "/")
$outAbsPath = Resolve-RelPath $outRelPath
$exportMode = ([string](Get-ConfigValue $cfg "export_mode" "release")).ToLowerInvariant()
$presetName = [string](Get-ConfigValue $cfg "preset_name" "Windows Desktop")
$doQa = $RunQA.IsPresent -or [bool](Get-ConfigValue $cfg "run_qa_before_build" $false)
$doImport = (-not $SkipImport.IsPresent) -and [bool](Get-ConfigValue $cfg "run_import" $true)
$doSmoke = (-not $SkipSmoke.IsPresent) -and [bool](Get-ConfigValue $cfg "run_smoke_test" $true)
$doZip = $CreateZip.IsPresent -or [bool](Get-ConfigValue $cfg "create_zip" $false)

$godotBin = Resolve-GodotBin ([string](Get-ConfigValue $cfg "godot_bin" ""))
$rceditBin = Resolve-RceditBin ([string](Get-ConfigValue $cfg "rcedit_bin" ""))

Write-Host "========================================" -ForegroundColor Yellow
Write-Host " pvz_rouge 一键重新打包" -ForegroundColor Yellow
Write-Host " Root   : $Root"
Write-Host " Config : $cfgFullPath"
Write-Host " Godot  : $godotBin"
Write-Host " Version: $effVersion ($effFileVer)"
Write-Host " Output : $outRelPath [$exportMode]"
Write-Host " Rcedit : $(if ($rceditBin -ne '') { $rceditBin } else { '(未检测到，将仅使用 Godot 内置资源修改)' })"
Write-Host "========================================" -ForegroundColor Yellow

Write-Step "1/5 处理图标与同步元信息"
Convert-IconAssets -SrcPath $effIcon -IsDryRun $DryRun.IsPresent
Sync-ProjectGodot -AppName $effAppName -AppVersion $effVersion -IsDryRun $DryRun.IsPresent
Sync-ExportPresets -Cfg $cfg -OutRelPath $outRelPath -FileVer $effFileVer -IsDryRun $DryRun.IsPresent

if ($doQa) {
    Write-Step "2/5 运行前置无头 QA 检查 (qa_check.ps1)"
    $qaScript = Join-Path $Root ".agents\skills\godot-headless-qa\scripts\qa_check.ps1"
    if ($DryRun) {
        Write-Host "  [DRY-RUN] powershell -ExecutionPolicy Bypass -File $qaScript"
    } else {
        $env:GODOT_BIN = $godotBin
        & powershell -ExecutionPolicy Bypass -File $qaScript
        if ($LASTEXITCODE -ne 0) { throw "前置 QA 检查失败 (EXIT=$LASTEXITCODE)，已中止打包。" }
    }
}

if ($doImport) {
    Write-Step "3/5 更新 Godot 资源导入缓存 (--import)"
    if ($DryRun) {
        Write-Host "  [DRY-RUN] `"$godotBin`" --headless --path `"$Root`" --import --quit"
    } else {
        & $godotBin --headless --path $Root --import --quit
        if ($LASTEXITCODE -ne 0) { throw "Godot --import 失败 (EXIT=$LASTEXITCODE)。" }
    }
}

Write-Step "4/5 导出 Windows 可执行程序"
$exportFlag = if ($exportMode -eq "debug") { "--export-debug" } else { "--export-release" }
if ($DryRun) {
    Write-Host "  [DRY-RUN] `"$godotBin`" --headless --path `"$Root`" $exportFlag `"$presetName`" `"$outRelPath`""
} else {
    $outParent = Split-Path $outAbsPath -Parent
    if (-not (Test-Path $outParent)) { New-Item -ItemType Directory -Path $outParent -Force | Out-Null }
    & $godotBin --headless --path $Root $exportFlag $presetName $outRelPath
    if ($LASTEXITCODE -ne 0) { throw "Godot 导出失败 (EXIT=$LASTEXITCODE)。" }
    if (-not (Test-Path $outAbsPath)) { throw "未找到导出的 exe 文件: $outAbsPath" }

    if ($rceditBin -ne "") {
        $icoAbs = Join-Path $Root "icon.ico"
        $rcArgs = @($outAbsPath, "--set-file-version", $effFileVer, "--set-product-version", $effFileVer,
            "--set-version-string", "ProductName", ([string](Get-ConfigValue $cfg "product_name" "PVZ Roguelike")),
            "--set-version-string", "FileDescription", ([string](Get-ConfigValue $cfg "file_description" "植物大战僵尸 · 肉鸽模式")))
        if (Test-Path $icoAbs) { $rcArgs += @("--set-icon", $icoAbs) }
        & $rceditBin @rcArgs
        if ($LASTEXITCODE -ne 0) { Write-Warning "rcedit 执行返回非零 ($LASTEXITCODE)" }
    }
    $item = Get-Item $outAbsPath
    $mb = [Math]::Round($item.Length / 1MB, 2)
    Write-Host "  [OK] 导出成功: $outAbsPath ($mb MB)" -ForegroundColor Green
}

Write-Step "5/5 导出后校验与可选归档"
if ($doSmoke) {
    if ($DryRun) {
        Write-Host "  [DRY-RUN] `"$outAbsPath`" --headless --quit-after 60"
    } else {
        & $outAbsPath --headless --quit-after 60
        if ($LASTEXITCODE -ne 0) { throw "导出 exe 无头冒烟测试失败 (EXIT=$LASTEXITCODE)。" }
        Write-Host "  [OK] 导出 exe 无头启动冒烟测试通过！" -ForegroundColor Green
    }
}

if ($doZip) {
    $zipName = "{0}_v{1}_win64.zip" -f ([System.IO.Path]::GetFileNameWithoutExtension($effOutName)), $effVersion.TrimStart("v", "V")
    $zipPath = Join-Path (Split-Path $outAbsPath -Parent) $zipName
    if ($DryRun) {
        Write-Host "  [DRY-RUN] 压缩分发包: $zipPath"
    } else {
        $srcList = @($outAbsPath)
        $pckPath = [System.IO.Path]::ChangeExtension($outAbsPath, ".pck")
        if (Test-Path $pckPath) { $srcList += $pckPath }
        Compress-Archive -Path $srcList -DestinationPath $zipPath -Force
        Write-Host "  [OK] 已生成分发压缩包: $zipPath" -ForegroundColor Green
    }
}

Write-Host "`n全部打包流程完成！" -ForegroundColor Green

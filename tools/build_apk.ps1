<#
.SYNOPSIS
    pvz_rouge 一键打包 Android APK 脚本 (Windows PowerShell 5.1)
.DESCRIPTION
    读取 export_presets.cfg 中的 Android 预设，自动定位 Godot 4.7、JDK、Android SDK 与 ADB，
    完成：
      1) 环境与预设校验（含可选前置 QA 检查）
      2) Godot 资源导入更新 (--import --quit，可 -SkipImport 跳过)
      3) 导出 APK（实时输出日志，并规避 Gradle daemon 占用控制台管道导致的卡死）
      4) APK 完整性、架构与版本元数据校验
      5) 可选自动安装并启动到 MuMu / Android 设备 (-Install / -Launch)
      6) 可选打开输出目录并选中 APK (-OpenFolder)
.EXAMPLE
    .\tools\build_apk.ps1
    .\tools\build_apk.ps1 -Install -Launch
    .\tools\build_apk.ps1 -SkipImport -Install -Launch -Device 127.0.0.1:5555
    .\tools\build_apk.ps1 -Mode release -RunQA
    .\tools\build_apk.ps1 -DryRun
#>
[CmdletBinding()]
param(
    [string]$PresetName = "Android",
    [string]$OutputPath = "",
    [ValidateSet("debug", "release")]
    [string]$Mode = "debug",
    [switch]$SkipImport,
    [switch]$RunQA,
    [switch]$Install,
    [switch]$Launch,
    [string]$Device = "127.0.0.1:5555",
    [switch]$OpenFolder,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$ExportPresetsPath = Join-Path $Root "export_presets.cfg"
$BuildConfigPath = Join-Path $Root "build_config.json"

function Write-Step([string]$Msg) {
    Write-Host "`n==> $Msg" -ForegroundColor Cyan
}

function Quote-Arg([string]$Value) {
    if ($null -eq $Value) { return '""' }
    if ($Value -match '[\s"]') {
        return '"' + ($Value -replace '(\\*)"', '$1$1\"') + '"'
    }
    return $Value
}

function Read-GodotEditorSetting([string]$Key) {
    $editorDir = Join-Path $env:APPDATA "Godot"
    if (-not (Test-Path -LiteralPath $editorDir)) { return "" }
    $cfgs = Get-ChildItem -LiteralPath $editorDir -Filter "editor_settings-4*.tres" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending
    $escaped = [regex]::Escape($Key)
    foreach ($f in $cfgs) {
        $m = Select-String -LiteralPath $f.FullName -Pattern ('^\s*' + $escaped + '\s*=\s*"([^"]*)"') | Select-Object -First 1
        if ($m -and $m.Matches.Count -gt 0) {
            $val = $m.Matches[0].Groups[1].Value -replace '\\\\', '\'
            if (-not [string]::IsNullOrWhiteSpace($val)) { return $val }
        }
    }
    return ""
}

function Get-FirstExistingPath([string[]]$Candidates) {
    foreach ($c in $Candidates) {
        if (-not [string]::IsNullOrWhiteSpace($c) -and (Test-Path -LiteralPath $c)) {
            return (Resolve-Path -LiteralPath $c).Path
        }
    }
    return ""
}

function Resolve-GodotBin {
    $cfgGodot = ""
    if (Test-Path -LiteralPath $BuildConfigPath) {
        try {
            $cfg = (Get-Content -LiteralPath $BuildConfigPath -Raw -Encoding UTF8) | ConvertFrom-Json
            if ($cfg.PSObject.Properties["godot_bin"]) { $cfgGodot = [string]$cfg.godot_bin }
        } catch {
            $cfgGodot = ""
        }
    }
    $cands = @(
        $env:GODOT_BIN,
        $cfgGodot,
        "D:\dev_sofeware\tools\godot4.7\Godot_v4.7.2-stable_win64_console.exe",
        "D:\dev\godot\Godot_v4.7-stable_win64_console.exe"
    )
    $found = Get-FirstExistingPath -Candidates $cands
    if ([string]::IsNullOrWhiteSpace($found)) {
        throw "未找到 Godot 4.7 控制台可执行文件，请设置 `$env:GODOT_BIN 或在 build_config.json 配置 godot_bin。"
    }
    return $found
}

function Resolve-JavaHome {
    $editorJava = Read-GodotEditorSetting -Key "export/android/java_sdk_path"
    $cands = @(
        $env:JAVA_HOME,
        $editorJava,
        "D:\dev_sofeware\tools\jdk21"
    )
    $found = Get-FirstExistingPath -Candidates $cands
    if ([string]::IsNullOrWhiteSpace($found)) {
        throw "未找到 JDK 目录，请设置 `$env:JAVA_HOME 或在 Godot 编辑器设置 export/android/java_sdk_path。"
    }
    return $found
}

function Resolve-AndroidSdk {
    $editorSdk = Read-GodotEditorSetting -Key "export/android/android_sdk_path"
    $cands = @(
        $env:ANDROID_HOME,
        $env:ANDROID_SDK_ROOT,
        $editorSdk,
        "D:\Android\sdk",
        "C:\Android\sdk"
    )
    $found = Get-FirstExistingPath -Candidates $cands
    if ([string]::IsNullOrWhiteSpace($found)) {
        throw "未找到 Android SDK 目录，请设置 `$env:ANDROID_SDK_ROOT 或在 Godot 编辑器设置 export/android/android_sdk_path。"
    }
    return $found
}

function Resolve-AdbBin([string]$SdkRoot) {
    $cmdAdb = Get-Command adb -ErrorAction SilentlyContinue
    $pathAdb = if ($cmdAdb) { $cmdAdb.Source } else { "" }
    $cands = @(
        (Join-Path $SdkRoot "platform-tools\adb.exe"),
        $pathAdb,
        "D:\Android\sdk\platform-tools\adb.exe",
        "C:\Android\sdk\platform-tools\adb.exe"
    )
    return (Get-FirstExistingPath -Candidates $cands)
}

function Read-AndroidPreset([string]$CfgPath, [string]$TargetName) {
    if (-not (Test-Path -LiteralPath $CfgPath)) {
        throw "未找到导出配置文件: $CfgPath"
    }
    $lines = Get-Content -LiteralPath $CfgPath -Encoding UTF8
    $presets = @{}
    $curIdx = ""
    $curKind = ""
    foreach ($raw in $lines) {
        $line = $raw.Trim()
        if ($line -match '^\[preset\.(\d+)\]$') {
            $curIdx = $Matches[1]
            $curKind = "base"
            if (-not $presets.ContainsKey($curIdx)) {
                $presets[$curIdx] = @{ Base = @{}; Options = @{} }
            }
            continue
        }
        if ($line -match '^\[preset\.(\d+)\.options\]$') {
            $curIdx = $Matches[1]
            $curKind = "options"
            if (-not $presets.ContainsKey($curIdx)) {
                $presets[$curIdx] = @{ Base = @{}; Options = @{} }
            }
            continue
        }
        if ($line -match '^\[.+\]$') {
            $curIdx = ""
            $curKind = ""
            continue
        }
        if ($curIdx -ne "" -and $line -match '^([^=]+)=(.*)$') {
            $k = $Matches[1].Trim()
            $v = $Matches[2].Trim()
            if ($v.StartsWith('"') -and $v.EndsWith('"') -and $v.Length -ge 2) {
                $v = $v.Substring(1, $v.Length - 2)
            }
            if ($curKind -eq "base") { $presets[$curIdx].Base[$k] = $v }
            elseif ($curKind -eq "options") { $presets[$curIdx].Options[$k] = $v }
        }
    }

    foreach ($idx in ($presets.Keys | Sort-Object { [int]$_ })) {
        $p = $presets[$idx]
        if ($p.Base.ContainsKey("name") -and $p.Base["name"] -eq $TargetName) {
            return $p
        }
    }
    throw "export_presets.cfg 中未找到名为 '$TargetName' 的导出预设。"
}

function Read-NewLogChunk([string]$FilePath, [ref]$Offset, [ref]$Collected) {
    if (-not (Test-Path -LiteralPath $FilePath)) { return "" }
    $fs = $null
    $sr = $null
    try {
        $fs = [System.IO.File]::Open($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        if ($fs.Length -le $Offset.Value) { return "" }
        [void]$fs.Seek($Offset.Value, [System.IO.SeekOrigin]::Begin)
        $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8, $true)
        $chunk = $sr.ReadToEnd()
        $Offset.Value = $fs.Position
        if (-not [string]::IsNullOrEmpty($chunk)) {
            $Collected.Value += $chunk
            Write-Host $chunk -NoNewline
        }
        return $chunk
    } catch {
        return ""
    } finally {
        if ($null -ne $sr) { $sr.Dispose() }
        elseif ($null -ne $fs) { $fs.Dispose() }
    }
}

function Get-ExportProgressSnapshot([string]$AndroidAssetsDir, [datetime]$SinceTime) {
    $fileCount = 0
    $totalBytes = [long]0
    if (Test-Path -LiteralPath $AndroidAssetsDir) {
        try {
            foreach ($p in [System.IO.Directory]::EnumerateFiles($AndroidAssetsDir, "*", [System.IO.SearchOption]::AllDirectories)) {
                try {
                    $fi = New-Object System.IO.FileInfo($p)
                    if ($fi.LastWriteTime -ge $SinceTime) {
                        $fileCount++
                        $totalBytes += $fi.Length
                    }
                } catch {
                    # 忽略导出并发替换时的瞬时文件异常
                }
            }
        } catch {
            # 目录正在被 Godot 清理或重建时跳过本轮采样
        }
    }
    return [PSCustomObject]@{
        Files = $fileCount
        SizeMB = [Math]::Round($totalBytes / 1MB, 1)
    }
}

function Strip-AnsiCodes([string]$Text) {
    if ([string]::IsNullOrEmpty($Text)) { return "" }
    return ($Text -replace '\x1b\[[0-9;]*[A-Za-z]', '')
}

function Get-JavaProcessCount {
    $procs = Get-Process -Name "java", "javaw" -ErrorAction SilentlyContinue
    if ($null -eq $procs) { return 0 }
    return @($procs).Count
}

function Get-ActiveGodotCpuText([System.Diagnostics.Process]$WrapperProc) {
    try {
        $total = $WrapperProc.TotalProcessorTime.TotalSeconds
        $children = Get-CimInstance Win32_Process -Filter "ParentProcessId = $($WrapperProc.Id)" -ErrorAction SilentlyContinue
        foreach ($c in @($children)) {
            if ($null -ne $c -and $c.Name -match '^Godot') {
                $cp = Get-Process -Id $c.ProcessId -ErrorAction SilentlyContinue
                if ($null -ne $cp) { $total += $cp.TotalProcessorTime.TotalSeconds }
            }
        }
        return ("{0:N1}s" -f $total)
    } catch {
        return "?"
    }
}

function Stop-GradleDaemonQuietly([string]$AndroidBuildDir) {
    $gradlew = Join-Path $AndroidBuildDir "gradlew.bat"
    if (-not (Test-Path -LiteralPath $gradlew)) { return }
    Write-Host "  [WARN] Godot 在导出完成后仍被子进程挂起，正在尝试执行 gradlew --stop..." -ForegroundColor Yellow
    Push-Location $AndroidBuildDir
    try {
        & cmd.exe /c "gradlew.bat --stop" | Out-Null
    } finally {
        Pop-Location
    }
}

function Verify-ApkOutput([string]$ApkPath, [datetime]$BuildStart, [string]$BuildMode) {
    if (-not (Test-Path -LiteralPath $ApkPath)) {
        throw "未找到导出的 APK 文件: $ApkPath"
    }
    $apkItem = Get-Item -LiteralPath $ApkPath
    if ($apkItem.LastWriteTime -lt $BuildStart.AddSeconds(-2)) {
        throw "APK 时间戳早于本次构建开始时间（可能导出未覆盖旧文件）: $($apkItem.LastWriteTime)"
    }
    $mb = [Math]::Round($apkItem.Length / 1MB, 2)

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [System.IO.Compression.ZipFile]::OpenRead($ApkPath)
    $entryCount = 0
    $hasManifest = $false
    $abis = New-Object System.Collections.Generic.HashSet[string]
    try {
        $entryCount = $zip.Entries.Count
        foreach ($e in $zip.Entries) {
            if ($e.FullName -eq "AndroidManifest.xml") { $hasManifest = $true }
            if ($e.FullName -match '^lib/([^/]+)/') {
                [void]$abis.Add($Matches[1])
            }
        }
    } finally {
        $zip.Dispose()
    }
    if (-not $hasManifest) {
        throw "APK 校验失败：压缩包内缺少 AndroidManifest.xml。"
    }
    $abiText = if ($abis.Count -gt 0) { ($abis | Sort-Object) -join ", " } else { "(无原生库)" }

    Write-Host "  [OK] APK 校验通过: $ApkPath" -ForegroundColor Green
    Write-Host "       大小: $mb MB | 时间: $($apkItem.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')) | 条目: $entryCount | ABI: $abiText"

    $metaVariant = if ($BuildMode -eq "release") { "release" } else { "debug" }
    $metaPath = Join-Path $Root "android\build\build\outputs\apk\standard\$metaVariant\output-metadata.json"
    if (Test-Path -LiteralPath $metaPath) {
        try {
            $meta = (Get-Content -LiteralPath $metaPath -Raw -Encoding UTF8) | ConvertFrom-Json
            $el = $meta.elements | Select-Object -First 1
            if ($el) {
                Write-Host "       元数据: $($meta.applicationId) | versionName=$($el.versionName) | versionCode=$($el.versionCode) | variant=$($meta.variantName)"
            }
        } catch {
            Write-Warning "读取 output-metadata.json 失败: $($_.Exception.Message)"
        }
    }
}

function Install-And-LaunchApk([string]$AdbBin, [string]$ApkPath, [string]$TargetDevice, [string]$PkgName, [bool]$DoLaunch) {
    if ([string]::IsNullOrWhiteSpace($AdbBin)) {
        throw "未找到 adb.exe，无法自动安装 APK。"
    }
    if ($TargetDevice -match '^\d+\.\d+\.\d+\.\d+:\d+$') {
        Write-Host "  [ADB] 连接设备 $TargetDevice ..."
        & $AdbBin connect $TargetDevice
    }
    $state = (& $AdbBin -s $TargetDevice get-state 2>$null | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $state -ne "device") {
        throw "设备 $TargetDevice 未就绪（当前状态: '$state'）。请先启动 MuMu 模拟器或连接真机后重试。"
    }
    Write-Host "  [ADB] 正在安装 APK 到 $TargetDevice ..."
    & $AdbBin -s $TargetDevice install -r -t $ApkPath
    if ($LASTEXITCODE -ne 0) {
        throw "adb install 失败 (EXIT=$LASTEXITCODE)。"
    }
    Write-Host "  [OK] 已成功安装到 $TargetDevice" -ForegroundColor Green

    if ($DoLaunch -and -not [string]::IsNullOrWhiteSpace($PkgName)) {
        Write-Host "  [ADB] 启动应用 $PkgName ..."
        & $AdbBin -s $TargetDevice shell monkey -p $PkgName -c android.intent.category.LAUNCHER 1
        if ($LASTEXITCODE -ne 0) {
            Write-Warning "应用启动命令返回非零 ($LASTEXITCODE)。"
        }
    }
}

# ==============================================================================
# 主流程
# ==============================================================================
$doInstall = $Install.IsPresent -or $Launch.IsPresent
$preset = Read-AndroidPreset -CfgPath $ExportPresetsPath -TargetName $PresetName

$presetOut = if ($preset.Base.ContainsKey("export_path") -and -not [string]::IsNullOrWhiteSpace($preset.Base["export_path"])) {
    $preset.Base["export_path"]
} else {
    "build/android/pvz_rouge_android15.apk"
}
$effOutPath = if (-not [string]::IsNullOrWhiteSpace($OutputPath)) { $OutputPath } else { $presetOut }
if ([System.IO.Path]::IsPathRooted($effOutPath)) {
    $outAbsPath = $effOutPath
    $outArgPath = $effOutPath
} else {
    $outAbsPath = Join-Path $Root ($effOutPath -replace '/', '\')
    $outArgPath = $effOutPath -replace '\\', '/'
}
$outDir = Split-Path $outAbsPath -Parent

$pkgName = if ($preset.Options.ContainsKey("package/unique_name")) { $preset.Options["package/unique_name"] } else { "com.pvzrouge.tower" }
$verName = if ($preset.Options.ContainsKey("version/name")) { $preset.Options["version/name"] } else { "" }
$verCode = if ($preset.Options.ContainsKey("version/code")) { $preset.Options["version/code"] } else { "" }
$useGradle = ($preset.Options.ContainsKey("gradle_build/use_gradle_build") -and $preset.Options["gradle_build/use_gradle_build"] -eq "true")
$targetSdk = if ($preset.Options.ContainsKey("gradle_build/target_sdk")) { $preset.Options["gradle_build/target_sdk"] } else { "" }

$godotBin = Resolve-GodotBin
$javaHome = Resolve-JavaHome
$androidSdk = Resolve-AndroidSdk
$adbBin = Resolve-AdbBin -SdkRoot $androidSdk

$env:GODOT_BIN = $godotBin
$env:JAVA_HOME = $javaHome
$env:ANDROID_HOME = $androidSdk
$env:ANDROID_SDK_ROOT = $androidSdk
$javaBin = Join-Path $javaHome "bin"
if ($env:PATH -notlike "*$javaBin*") {
    $env:PATH = "$javaBin;$env:PATH"
}

$exportFlag = if ($Mode -eq "release") { "--export-release" } else { "--export-debug" }
$logFile = Join-Path $outDir "last_export.log"
$errLogFile = Join-Path $outDir "last_export.err.log"
$androidBuildDir = Join-Path $Root "android\build"

Write-Host "========================================" -ForegroundColor Yellow
Write-Host " pvz_rouge 一键打包 Android APK" -ForegroundColor Yellow
Write-Host " Root    : $Root"
Write-Host " Godot   : $godotBin"
Write-Host " JDK     : $javaHome"
Write-Host " SDK     : $androidSdk"
Write-Host " Preset  : $PresetName [$Mode] (Gradle=$useGradle, targetSdk=$targetSdk)"
Write-Host " Package : $pkgName (v$verName / code=$verCode)"
Write-Host " Output  : $outAbsPath"
if ($doInstall) {
    Write-Host " Device  : $Device (ADB=$(if ($adbBin) { $adbBin } else { '未找到' }), Launch=$($Launch.IsPresent))"
}
Write-Host "========================================" -ForegroundColor Yellow

Write-Step "1/5 构建环境与工程校验"
if ($useGradle -and -not (Test-Path -LiteralPath (Join-Path $androidBuildDir "gradlew.bat"))) {
    throw "预设启用了 Gradle 构建，但未找到 $androidBuildDir\gradlew.bat。请在 Godot 编辑器执行 [项目 -> 安装 Android 构建模板]。"
}
if ($Mode -eq "debug") {
    $debugKeystore = Read-GodotEditorSetting -Key "export/android/debug_keystore"
    if ([string]::IsNullOrWhiteSpace($debugKeystore)) {
        $debugKeystore = Join-Path $env:APPDATA "Godot\keystores\debug.keystore"
    }
    if (-not (Test-Path -LiteralPath $debugKeystore)) {
        Write-Warning "未检测到 debug.keystore: $debugKeystore（若导出失败，请在 Godot 编辑器配置调试密钥库）。"
    } else {
        Write-Host "  [OK] Debug Keystore: $debugKeystore"
    }
}
$templateDir = Join-Path $env:APPDATA "Godot\export_templates"
if (-not (Test-Path -LiteralPath $templateDir)) {
    Write-Warning "未检测到默认导出模板目录: $templateDir"
} else {
    Write-Host "  [OK] Export Templates: $templateDir"
}

if ($RunQA) {
    Write-Step "2/5 运行前置无头 QA 检查 (qa_check.ps1)"
    $qaScript = Join-Path $Root ".agents\skills\godot-headless-qa\scripts\qa_check.ps1"
    if ($DryRun) {
        Write-Host "  [DRY-RUN] powershell -ExecutionPolicy Bypass -File `"$qaScript`""
    } else {
        & powershell -ExecutionPolicy Bypass -File $qaScript
        if ($LASTEXITCODE -ne 0) {
            throw "前置 QA 检查失败 (EXIT=$LASTEXITCODE)，已中止打包。"
        }
    }
} else {
    Write-Step "2/5 跳过前置无头 QA 检查（可加 -RunQA 启用）"
}

if (-not $SkipImport) {
    Write-Step "3/5 更新 Godot 资源导入缓存 (--import --quit)"
    if ($DryRun) {
        Write-Host "  [DRY-RUN] `"$godotBin`" --headless --path `"$Root`" --import --quit"
    } else {
        & $godotBin --headless --path $Root --import --quit
        if ($LASTEXITCODE -ne 0) {
            throw "Godot --import 失败 (EXIT=$LASTEXITCODE)。"
        }
        Write-Host "  [OK] 资源导入缓存已更新" -ForegroundColor Green
    }
} else {
    Write-Step "3/5 跳过资源导入缓存更新 (-SkipImport)"
}

Write-Step "4/5 导出 Android APK ($exportFlag)"
$godotArgs = @(
    "--headless",
    "--path", (Quote-Arg $Root),
    $exportFlag,
    (Quote-Arg $PresetName),
    (Quote-Arg $outArgPath)
)
if ($DryRun) {
    Write-Host "  [DRY-RUN] `"$godotBin`" $($godotArgs -join ' ')"
    Write-Host "  [DRY-RUN] 日志文件: $logFile / $errLogFile"
} else {
    if (-not (Test-Path -LiteralPath $outDir)) {
        New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    }
    if (Test-Path -LiteralPath $logFile) { Remove-Item -LiteralPath $logFile -Force }
    if (Test-Path -LiteralPath $errLogFile) { Remove-Item -LiteralPath $errLogFile -Force }

    $buildStart = Get-Date
    $proc = Start-Process -FilePath $godotBin -ArgumentList $godotArgs -WorkingDirectory $Root `
        -RedirectStandardOutput $logFile -RedirectStandardError $errLogFile -NoNewWindow -PassThru

    $outOffset = [long]0
    $errOffset = [long]0
    $outText = ""
    $errText = ""
    $doneExportAt = $null
    $lastApkSize = [long]-1
    $stableSince = $null
    $forcedUnblock = $false

    $androidAssetsDir = Join-Path $androidBuildDir "src\main\assets"
    $lastLogActivityAt = $buildStart
    $lastHeartbeatAt = $buildStart
    $heartbeatIntervalSec = 10
    $gradleEntered = $false

    while (-not $proc.HasExited) {
        Start-Sleep -Milliseconds 1000
        $outChunk = Read-NewLogChunk -FilePath $logFile -Offset ([ref]$outOffset) -Collected ([ref]$outText)
        $errChunk = Read-NewLogChunk -FilePath $errLogFile -Offset ([ref]$errOffset) -Collected ([ref]$errText)
        $now = Get-Date
        if (-not [string]::IsNullOrEmpty($outChunk) -or -not [string]::IsNullOrEmpty($errChunk)) {
            $lastLogActivityAt = $now
            $lastHeartbeatAt = $now
        } elseif (($now - $lastLogActivityAt).TotalSeconds -ge 6 -and ($now - $lastHeartbeatAt).TotalSeconds -ge $heartbeatIntervalSec) {
            $lastHeartbeatAt = $now
            $elapsed = [int](($now - $buildStart).TotalSeconds)
            $cpuText = Get-ActiveGodotCpuText -WrapperProc $proc
            $javaCount = Get-JavaProcessCount
            if ($javaCount -gt 0 -and -not $gradleEntered) {
                $gradleEntered = $true
                Write-Host "  [进度 +${elapsed}s] 已检测到 Gradle/Java 进程 (java=$javaCount)，进入 APK 编译与签名阶段..." -ForegroundColor DarkCyan
            } elseif ($gradleEntered -or $javaCount -gt 0) {
                Write-Host "  [进度 +${elapsed}s] Gradle 编译/打包中... (java=$javaCount | Godot CPU=$cpuText)" -ForegroundColor DarkGray
            } else {
                $snap = Get-ExportProgressSnapshot -AndroidAssetsDir $androidAssetsDir -SinceTime $buildStart.AddSeconds(-2)
                if ($snap.Files -gt 0) {
                    Write-Host "  [进度 +${elapsed}s] Godot 导出资源中: 已更新 $($snap.Files) 个文件 ($($snap.SizeMB) MB) | CPU=$cpuText" -ForegroundColor DarkGray
                } else {
                    Write-Host "  [进度 +${elapsed}s] Godot 正在准备导出资源... | CPU=$cpuText" -ForegroundColor DarkGray
                }
            }
        }

        $cleanOutText = Strip-AnsiCodes -Text $outText
        if ($cleanOutText -match '\[\s*DONE\s*\]\s*export') {
            if ($null -eq $doneExportAt) {
                $doneExportAt = Get-Date
                Write-Host "  [进度 +$([int](($doneExportAt - $buildStart).TotalSeconds))s] 检测到 [ DONE ] export，正在等待 APK 落盘并收尾..." -ForegroundColor DarkCyan
            }
            if (Test-Path -LiteralPath $outAbsPath) {
                $curItem = Get-Item -LiteralPath $outAbsPath
                if ($curItem.LastWriteTime -ge $buildStart.AddSeconds(-2)) {
                    if ($curItem.Length -eq $lastApkSize) {
                        if ($null -eq $stableSince) { $stableSince = Get-Date }
                    } else {
                        $lastApkSize = $curItem.Length
                        $stableSince = Get-Date
                    }
                    $doneElapsed = ((Get-Date) - $doneExportAt).TotalSeconds
                    $stableElapsed = ((Get-Date) - $stableSince).TotalSeconds
                    if ($doneElapsed -ge 15 -and $stableElapsed -ge 6) {
                        $forcedUnblock = $true
                        Stop-GradleDaemonQuietly -AndroidBuildDir $androidBuildDir
                        if (-not $proc.WaitForExit(10000)) {
                            Write-Host "  [WARN] APK 已导出完成，但 Godot 进程仍未退出，正在结束 PID=$($proc.Id)..." -ForegroundColor Yellow
                            Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
                        }
                        break
                    }
                }
            }
        }
    }

    [void](Read-NewLogChunk -FilePath $logFile -Offset ([ref]$outOffset) -Collected ([ref]$outText))
    [void](Read-NewLogChunk -FilePath $errLogFile -Offset ([ref]$errOffset) -Collected ([ref]$errText))

    if (-not $forcedUnblock -and $proc.ExitCode -ne 0) {
        throw "Godot 导出失败 (EXIT=$($proc.ExitCode))，请查看日志: $logFile / $errLogFile"
    }
    $elapsedSec = [Math]::Round(((Get-Date) - $buildStart).TotalSeconds, 1)
    Write-Host "`n  [OK] 导出阶段结束，耗时 ${elapsedSec}s（完整日志: $logFile）" -ForegroundColor Green
}

Write-Step "5/5 APK 校验与后续操作"
if ($DryRun) {
    Write-Host "  [DRY-RUN] 将校验 APK 大小、AndroidManifest.xml、ABI 及 output-metadata.json"
    if ($doInstall) {
        Write-Host "  [DRY-RUN] 将通过 $adbBin 安装到 $Device (Launch=$($Launch.IsPresent))"
    }
    if ($OpenFolder) {
        Write-Host "  [DRY-RUN] 将打开资源管理器并选中 $outAbsPath"
    }
} else {
    Verify-ApkOutput -ApkPath $outAbsPath -BuildStart $buildStart -BuildMode $Mode
    if ($doInstall) {
        Install-And-LaunchApk -AdbBin $adbBin -ApkPath $outAbsPath -TargetDevice $Device -PkgName $pkgName -DoLaunch $Launch.IsPresent
    }
    if ($OpenFolder) {
        Start-Process -FilePath "explorer.exe" -ArgumentList ('/select,"' + $outAbsPath + '"') | Out-Null
    }
}

Write-Host "`n全部 APK 打包流程完成！" -ForegroundColor Green

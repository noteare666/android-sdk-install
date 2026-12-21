# PowerShell installer for Android SDK / NDK (Windows host, aarch64/x86_64)
# 改编自 install_android_sdk.sh；二进制包来自 HomuHomu833。
# 远程直跑：irm https://raw.githubusercontent.com/noteare666/android-sdk-install/main/install_android_sdk.ps1 | iex
# 用法（先设变量再直跑）：
#   $env:ANDROID_API_LEVEL = "31"; $env:HOST = "x86_64-windows"; irm <url> | iex
#   （ANDROID_LEVEL_API 与 ANDROID_API_LEVEL 等价）
# 直接给版本：$env:SDK_VERSION="31.0.3"; $env:NDK_VERSION="r23"; irm <url> | iex

$ErrorActionPreference = "Stop"

# ===== 配置（环境变量覆盖，未设置则用默认值）=====
function Get-Var([string]$name, [string]$default) {
    $v = [Environment]::GetEnvironmentVariable($name)
    if ([string]::IsNullOrEmpty($v)) { return $default }
    return $v
}

$ANDROID_LEVEL_API = Get-Var "ANDROID_LEVEL_API" (Get-Var "ANDROID_API_LEVEL" "")
$HOST_ARCH = Get-Var "HOST" "x86_64-w64-mingw32"

# API level -> SDK(build-tools) / NDK tag 映射，支持 21-37
$apiSdk = ""; $apiNdk = ""
if ($ANDROID_LEVEL_API -ne "") {
    $apiMap = @{
        "21"=@("29.0.6","r20"); "22"=@("29.0.6","r20"); "23"=@("29.0.6","r20");
        "24"=@("29.0.6","r20"); "25"=@("29.0.6","r20"); "26"=@("29.0.6","r20");
        "27"=@("29.0.6","r20"); "28"=@("29.0.6","r20"); "29"=@("29.0.6","r20");
        "30"=@("30.0.5","r21"); "31"=@("31.0.3","r23"); "32"=@("32.0.0","r24");
        "33"=@("33.0.3","r25"); "34"=@("34.0.5","r26"); "35"=@("35.0.2","r27");
        "36"=@("36.0.1","r28"); "37"=@("37.0.0","r29")
    }
    if ($apiMap.ContainsKey($ANDROID_LEVEL_API)) {
        $apiSdk = $apiMap[$ANDROID_LEVEL_API][0]
        $apiNdk = $apiMap[$ANDROID_LEVEL_API][1]
    } else {
        $apiSdk = "35.0.0"; $apiNdk = "r30"  # 未知 level：工具默认，platform 照装
    }
}

# 显式 > API 映射 > 默认
$SDK_VERSION = Get-Var "SDK_VERSION" $(if ($apiSdk) { $apiSdk } else { "35.0.0" })
$NDK_VERSION = Get-Var "NDK_VERSION" $(if ($apiNdk) { $apiNdk } else { "r30" })
$SDK_TARGET = Get-Var "SDK_TARGET" $HOST_ARCH
$NDK_TARGET = Get-Var "NDK_TARGET" $HOST_ARCH

# 安装目录：默认 $HOME\android-sdk；可用 INSTALL_DIR 指定
$INSTALL_DIR = Get-Var "INSTALL_DIR" (Join-Path $HOME "android-sdk")
$SDK_DIR = Join-Path $INSTALL_DIR "android-sdk"
$NDK_DIR = Join-Path $INSTALL_DIR "android-ndk"

$MIRRORS = @(
    "https://gh-proxy.com/",
    "https://ghproxy.net/",
    "https://github.moeyy.xyz/",
    "https://gh.llkk.cc/",
    ""
)

function Write-Log($msg, $color = "Cyan") { Write-Host $msg -ForegroundColor $color }

function Get-UrlWithMirror([string]$githubUrl, [string]$outFile) {
    foreach ($m in $MIRRORS) {
        $label = if ($m) { $m } else { "GitHub 直连" }
        $url = "$m$githubUrl"
        Write-Log "下载尝试: $label" "Cyan"
        try {
            Invoke-WebRequest -Uri $url -OutFile $outFile -UseBasicParsing -TimeoutSec 60
            if ((Get-Item $outFile).Length -gt 0) { Write-Log "成功: $label" "Green"; return }
        } catch { Write-Log "失败: $label" "Yellow"; Remove-Item -Force $outFile -ErrorAction SilentlyContinue }
    }
    throw "所有镜像均下载失败: $githubUrl"
}

function Expand-Archive7zOrZip($archive, $dest) {
    # 优先用 7z（支持 .7z/.tar.xz），否则 zip
    if ($archive -match '\.tar\.xz$') {
        # Windows 无 tar.xz 原生支持，优先尝试 bsdtar/tar
        $tar = Get-Command tar -ErrorAction SilentlyContinue
        if ($tar) { tar -xJf $archive -C $dest; return }
        throw "需要 tar 支持 .tar.xz（Windows 10+ 自带 tar 或安装 7-Zip）"
    }
    if ($archive -match '\.7z$') {
        $sevenz = Get-Command 7z -ErrorAction SilentlyContinue
        if (-not $sevenz) { throw "解压 .7z 需要 7-Zip（安装后确保 7z 在 PATH）" }
        & 7z x $archive "-o$dest" -y | Out-Null
        return
    }
    Expand-Archive -Path $archive -DestinationPath $dest -Force
}

function Download-And-Extract([string]$githubUrl, [string]$targetDir) {
    $file = [IO.Path]::GetFileName($githubUrl)
    $tmp = Join-Path $env:TEMP $file
    $ext = Join-Path $env:TEMP ("extract-" + [IO.Path]::GetFileName($targetDir))
    Write-Log "下载 $file"
    Get-UrlWithMirror $githubUrl $tmp
    New-Item -ItemType Directory -Force -Path $ext | Out-Null
    Expand-Archive7zOrZip $tmp $ext
    # 找顶层目录 -> 移动到 targetDir
    $top = Get-ChildItem -Directory $ext | Select-Object -First 1
    if (-not $top) { throw "包内没有顶层目录: $file" }
    Remove-Item -Recurse -Force $targetDir -ErrorAction SilentlyContinue
    Move-Item $top.FullName $targetDir
    Remove-Item -Force $tmp -ErrorAction SilentlyContinue
    Remove-Item -Recurse -Force $ext -ErrorAction SilentlyContinue
}

function Install-Platform {
    if (-not $ANDROID_LEVEL_API) { return }
    # ASI_NO_USE_SDKMANAGER: 设置后完全跳过 sdkmanager（不装 platform、不跑 licenses）
    if ([Environment]::GetEnvironmentVariable("ASI_NO_USE_SDKMANAGER")) {
        Write-Log "ASI_NO_USE_SDKMANAGER 已设置，跳过 sdkmanager/platform 安装" "Cyan"
        return
    }
    $mgr = Join-Path $SDK_DIR "cmdline-tools\latest\bin\sdkmanager.bat"
    if (-not (Test-Path $mgr)) { Write-Log "sdkmanager 未找到，跳过 platform" "Yellow"; return }
    Write-Log "用 sdkmanager 安装 platform android-$ANDROID_LEVEL_API"
    try {
        "y`n" * 100 | & $mgr "--sdk_root=$SDK_DIR" --licenses | Out-Null
        "y`n" | & $mgr "--sdk_root=$SDK_DIR" "platforms;android-$ANDROID_LEVEL_API"
        Write-Log "platform android-$ANDROID_LEVEL_API 安装完成" "Green"
    } catch { Write-Log "platform 安装失败（网络？），可手动重试: $mgr" "Yellow" }
}

function Set-EnvPaths {
    $sdkCmds = Join-Path $SDK_DIR "cmdline-tools\latest\bin"
    $platTools = Join-Path $SDK_DIR "platform-tools"
    $ndkBin = $NDK_DIR
    [Environment]::SetEnvironmentVariable("ANDROID_HOME", $SDK_DIR, "User")
    [Environment]::SetEnvironmentVariable("ANDROID_NDK_HOME", $NDK_DIR, "User")
    [Environment]::SetEnvironmentVariable("ANDROID_NDK_ROOT", $NDK_DIR, "User")
    $cur = [Environment]::GetEnvironmentVariable("Path", "User")
    foreach ($p in @($sdkCmds, $platTools, $ndkBin)) {
        if ($cur -notlike "*$p*") { $cur = "$cur;$p" }
    }
    [Environment]::SetEnvironmentVariable("Path", $cur, "User")
    $env:Path = "$sdkCmds;$platTools;$ndkBin;$env:Path"
    Write-Log "环境变量已写入（重开终端生效）" "Green"
}

Write-Log "Android SDK / NDK Installer (PowerShell)" "Green"
Write-Log "SDK: $SDK_VERSION ($SDK_TARGET)  NDK: $NDK_VERSION ($NDK_TARGET)" "Green"
Write-Log "安装目录: $INSTALL_DIR"
New-Item -ItemType Directory -Force -Path $INSTALL_DIR | Out-Null

$sdkUrl = "https://github.com/HomuHomu833/android-sdk-custom/releases/download/$SDK_VERSION/android-sdk-$SDK_TARGET.tar.xz"
# Windows 包是 .7z；若 TARGET 是 windows，优先 .7z
if ($SDK_TARGET -match 'windows|mingw') {
    $sdkUrl = "https://github.com/HomuHomu833/android-sdk-custom/releases/download/$SDK_VERSION/android-sdk-$SDK_TARGET.7z"
}
$ndkUrl = "https://github.com/HomuHomu833/android-ndk-custom/releases/download/$NDK_VERSION/android-ndk-$NDK_VERSION-$NDK_TARGET.tar.xz"
if ($NDK_TARGET -match 'windows|mingw') {
    $ndkUrl = "https://github.com/HomuHomu833/android-ndk-custom/releases/download/$NDK_VERSION/android-ndk-$NDK_VERSION-$NDK_TARGET.7z"
}

Download-And-Extract $sdkUrl $SDK_DIR
Download-And-Extract $ndkUrl $NDK_DIR
Install-Platform
Set-EnvPaths

Write-Log "完成！SDK=$SDK_DIR  NDK=$NDK_DIR" "Green"
if ($ANDROID_LEVEL_API) { Write-Log "API level: $ANDROID_LEVEL_API (platform via sdkmanager)" "Green" }

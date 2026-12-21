# PowerShell uninstaller for Android SDK / NDK (Windows)
# 远程直跑：irm https://raw.githubusercontent.com/noteare666/android-sdk-install/main/uninstall_android_sdk.ps1 | iex
# 环境变量 INSTALL_DIR 需与安装时一致（默认 $HOME\android-sdk）

$ErrorActionPreference = "Continue"

function Get-Var([string]$name, [string]$default) {
    $v = [Environment]::GetEnvironmentVariable($name)
    if ([string]::IsNullOrEmpty($v)) { return $default }
    return $v
}

$INSTALL_DIR = Get-Var "INSTALL_DIR" (Join-Path $HOME "android-sdk")
$SDK_DIR = Join-Path $INSTALL_DIR "android-sdk"
$NDK_DIR = Join-Path $INSTALL_DIR "android-ndk"

Write-Host "Android SDK / NDK Uninstaller" -ForegroundColor Green
Write-Host "安装目录: $INSTALL_DIR"

foreach ($dir in @($SDK_DIR, $NDK_DIR)) {
    if (Test-Path $dir) {
        Write-Host "删除 $dir" -ForegroundColor Yellow
        Remove-Item -Recurse -Force $dir -ErrorAction SilentlyContinue
    } else {
        Write-Host "未找到，跳过: $dir" -ForegroundColor Cyan
    }
}

# 清理用户级环境变量
foreach ($name in @("ANDROID_HOME", "ANDROID_NDK_HOME", "ANDROID_NDK_ROOT")) {
    [Environment]::SetEnvironmentVariable($name, $null, "User")
    [Environment]::SetEnvironmentVariable($name, $null, "Process")
}

# 从用户 Path 里移除 SDK/NDK 相关条目
$path = [Environment]::GetEnvironmentVariable("Path", "User")
if ($path) {
    $parts = $path -split ';' | Where-Object {
        $_ -and ($_ -notlike "*$SDK_DIR*") -and ($_ -notlike "*$NDK_DIR*")
    }
    [Environment]::SetEnvironmentVariable("Path", ($parts -join ';'), "User")
}

Write-Host "卸载完成。重开终端生效。" -ForegroundColor Green

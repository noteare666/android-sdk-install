#!/bin/bash

# Android SDK / NDK installer for macOS (bash 3.2+ compatible)
# 二进制包来源：HomuHomu833/android-sdk-custom 与 HomuHomu833/android-ndk-custom
# 远程直跑：
#   curl -kfsSL https://raw.githubusercontent.com/noteare666/android-sdk-install/main/install_android_sdk_macos.sh | bash
#   curl -kfsSL ... | ANDROID_API_LEVEL=31 bash
set -e

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# ===== 配置（环境变量覆盖；未设置走默认）=====
# 按 uname -m 自动检测 macOS 架构
case "$(uname -m)" in
    arm64|aarch64) default_host="arm64-apple-darwin" ;;
    x86_64)        default_host="x86_64-apple-darwin" ;;
    *)             default_host="arm64-apple-darwin" ;;
esac

ANDROID_LEVEL_API="${ANDROID_LEVEL_API:-${ANDROID_API_LEVEL:-}}"
HOST="${HOST:-$default_host}"

# API level -> SDK(build-tools) / NDK tag 映射（21-37）
api_sdk=""; api_ndk=""
if [ -n "$ANDROID_LEVEL_API" ]; then
    case "$ANDROID_LEVEL_API" in
        21|22|23|24|25|26|27|28|29) api_sdk="29.0.6"; api_ndk="r20" ;;
        30) api_sdk="30.0.5"; api_ndk="r21" ;;
        31) api_sdk="31.0.3"; api_ndk="r23" ;;
        32) api_sdk="32.0.0"; api_ndk="r24" ;;
        33) api_sdk="33.0.3"; api_ndk="r25" ;;
        34) api_sdk="34.0.5"; api_ndk="r26" ;;
        35) api_sdk="35.0.2"; api_ndk="r27" ;;
        36) api_sdk="36.0.1"; api_ndk="r28" ;;
        37) api_sdk="37.0.0"; api_ndk="r29" ;;
        *)  api_sdk="35.0.0"; api_ndk="r30" ;;
    esac
fi

SDK_VERSION="${SDK_VERSION:-${api_sdk:-35.0.0}}"
NDK_VERSION="${NDK_VERSION:-${api_ndk:-r30}}"
SDK_TARGET="${SDK_TARGET:-$HOST}"
NDK_TARGET="${NDK_TARGET:-$HOST}"

INSTALL_DIR="${INSTALL_DIR:-$HOME/android-sdk}"
SDK_DIR="$INSTALL_DIR/android-sdk"
NDK_DIR="$INSTALL_DIR/android-ndk"
TMP_DIR="${TMPDIR:-/tmp}/android-sdk-install"

SDK_URL="https://github.com/HomuHomu833/android-sdk-custom/releases/download/$SDK_VERSION/android-sdk-$SDK_TARGET.tar.xz"
NDK_URL="https://github.com/HomuHomu833/android-ndk-custom/releases/download/$NDK_VERSION/android-ndk-$NDK_VERSION-$NDK_TARGET.tar.xz"

MIRRORS=(
    ""
    "https://gh-proxy.com/"
    "https://ghproxy.net/"
    "https://github.moeyy.xyz/"
    "https://gh.llkk.cc/"
    "https://gh-proxy.org/"
    "https://ghp.meta.tl/"
    "https://ghfast.top/"
)

ZSHRC="$HOME/.zshrc"
BASH_PROFILE="$HOME/.bash_profile"

download_file() {
    local github_url="$1" out_file="$2" prefix url label filename
    filename=$(basename "$github_url")
    for prefix in "${MIRRORS[@]}"; do
        url="${prefix}${github_url}"
        if [ -z "$prefix" ]; then label="GitHub 直连"; else label="$prefix"; fi
        log_info "下载 $filename — 尝试: $label"
        if curl -L --fail --connect-timeout 15 --speed-time 30 --speed-limit 10240 "$url" -o "$out_file" && [ -s "$out_file" ]; then
            log_success "下载成功: $label"
            return 0
        fi
        rm -f "$out_file"
        log_warning "失败: $label"
    done
    log_error "所有镜像均下载失败: $filename"
}

extract_tar_xz() {
    local archive="$1" dest="$2"
    mkdir -p "$dest"
    if tar -xJf "$archive" -C "$dest" 2>/dev/null; then return 0; fi
    # macOS 老版本 bsdtar 不支持 -J 时退回 xz 管道
    if command -v xz >/dev/null 2>&1; then
        xz -dc "$archive" | tar -xf - -C "$dest" && return 0
    fi
    return 1
}

download_and_extract() {
    local url="$1" target_dir="$2" filename tmp_file extract_dir top d
    filename=$(basename "$url")
    tmp_file="$TMP_DIR/$filename"
    extract_dir="$TMP_DIR/extract-$(basename "$target_dir")"
    log_info "下载并解压 $filename"
    download_file "$url" "$tmp_file"
    mkdir -p "$extract_dir"
    extract_tar_xz "$tmp_file" "$extract_dir" || log_error "解压失败: $filename"
    top=""
    for d in "$extract_dir"/*/; do
        if [ -d "$d" ]; then top="${d%/}"; break; fi
    done
    [ -n "$top" ] || log_error "包内没有顶层目录: $filename"
    rm -rf "$target_dir"
    mv "$top" "$target_dir"
    rm -f "$tmp_file"; rm -rf "$extract_dir"
}

install_platform() {
    [ -n "$ANDROID_LEVEL_API" ] || return 0
    if [ -n "${ASI_NO_USE_SDKMANAGER:-}" ]; then
        log_info "ASI_NO_USE_SDKMANAGER 已设置，跳过 sdkmanager/platform 安装"
        return 0
    fi
    local sdkmanager="$SDK_DIR/cmdline-tools/latest/bin/sdkmanager"
    if [ ! -x "$sdkmanager" ]; then
        log_warning "sdkmanager 未找到，跳过 platform 安装"
        return 0
    fi
    if ! command -v java >/dev/null 2>&1; then
        log_warning "未检测到 java，跳过 platform 安装（可 brew install openjdk@21）"
        return 0
    fi
    log_info "用 sdkmanager 安装 platform android-$ANDROID_LEVEL_API ..."
    if printf 'y\n%.0s' {1..100} | "$sdkmanager" --sdk_root="$SDK_DIR" --licenses >/dev/null 2>&1 \
       && printf 'y\n' | "$sdkmanager" --sdk_root="$SDK_DIR" "platforms;android-$ANDROID_LEVEL_API"; then
        log_success "platform android-$ANDROID_LEVEL_API 安装完成"
    else
        log_warning "platform 安装失败，可手动重试: $sdkmanager --sdk_root=$SDK_DIR \"platforms;android-$ANDROID_LEVEL_API\""
    fi
}

remove_existing_env() {
    local config_file="$1"
    [ -f "$config_file" ] || return 0
    grep -v -E "ANDROID_(HOME|NDK_HOME|NDK_ROOT|LEVEL_API|API_LEVEL)|^export +HOST=|JAVA_HOME|Android SDK and NDK paths|\$(ANDROID_HOME|JAVA_HOME|ANDROID_NDK)" \
        "$config_file" > "${config_file}.tmp" || true
    mv "${config_file}.tmp" "$config_file"
}

update_shell_config() {
    local config_file="$1" old_host="" old_aal=""
    # 先读取原有 HOST / AAL，避免覆盖用户既有设置
    if [ -f "$config_file" ]; then
        old_host=$(grep -E '^export +HOST=' "$config_file" | tail -1 || true)
        old_aal=$(grep -E '^export +(ANDROID_LEVEL_API|ANDROID_API_LEVEL)=' "$config_file" | tail -1 || true)
    fi
    remove_existing_env "$config_file"
    {
        echo ""
        echo "# Android SDK and NDK paths"
        echo "export ANDROID_HOME=\"$SDK_DIR\""
        echo "export ANDROID_NDK_HOME=\"$NDK_DIR\""
        echo "export ANDROID_NDK_ROOT=\"$NDK_DIR\""
        echo "export PATH=\"\$ANDROID_HOME/cmdline-tools/latest/bin:\$ANDROID_HOME/platform-tools:\$ANDROID_NDK_HOME:\$PATH\""
        if [ -n "$old_host" ]; then echo "$old_host"
        elif [ -n "$HOST" ]; then echo "export HOST=\"$HOST\""; fi
        if [ -n "$old_aal" ]; then echo "$old_aal"
        elif [ -n "$ANDROID_LEVEL_API" ]; then echo "export ANDROID_LEVEL_API=\"$ANDROID_LEVEL_API\""; fi
    } >> "$config_file"
    log_info "已更新 $config_file"
}

setup_environment() {
    export ANDROID_HOME="$SDK_DIR" ANDROID_NDK_HOME="$NDK_DIR" ANDROID_NDK_ROOT="$NDK_DIR"
    export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$NDK_DIR:$PATH"
    update_shell_config "$ZSHRC"
    [ -f "$BASH_PROFILE" ] && update_shell_config "$BASH_PROFILE"
}

main() {
    [ "$(uname -s)" = "Darwin" ] || log_warning "非 macOS 系统，本脚本为 macOS 设计（仍将尝试运行）"
    echo -e "${GREEN}Android SDK / NDK Installer for macOS${NC}"
    echo "======================================"
    echo "SDK: $SDK_VERSION ($SDK_TARGET)"
    echo "NDK: $NDK_VERSION ($NDK_TARGET)"
    echo "安装目录: $INSTALL_DIR"

    mkdir -p "$TMP_DIR" "$INSTALL_DIR"
    if [ -d "$SDK_DIR" ]; then log_warning "移除旧 SDK: $SDK_DIR"; rm -rf "$SDK_DIR"; fi
    if [ -d "$NDK_DIR" ]; then log_warning "移除旧 NDK: $NDK_DIR"; rm -rf "$NDK_DIR"; fi

    download_and_extract "$SDK_URL" "$SDK_DIR"
    download_and_extract "$NDK_URL" "$NDK_DIR"
    setup_environment
    install_platform
    rm -rf "$TMP_DIR"

    log_success "完成！"
    echo "SDK: $SDK_DIR"
    echo "NDK: $NDK_DIR"
    echo "执行 source $ZSHRC 或重开终端生效；验证：sdkmanager --list && ndk-build --version"
}

main "$@"

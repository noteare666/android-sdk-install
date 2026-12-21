#!/bin/bash

# Android SDK and NDK installer script (Termux / Android aarch64)
# 改编自 Keyaru-code/android-sdk-termux 的 android-sdk.sh
# 二进制包来源：HomuHomu833/android-sdk-custom 与 HomuHomu833/android-ndk-custom
set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ===== 版本配置 =====
# 三种配置方式（优先级从高到低）：
#   1) 直接给 SDK_VERSION / NDK_VERSION / SDK_TARGET / NDK_TARGET
#   2) 给 ANDROID_LEVEL_API 或 ANDROID_API_LEVEL（两者等价，自动映射 SDK/NDK 版本）、
#      HOST（统一设两个 TARGET）
#   3) 都不给 → 默认值（SDK 35.0.0 / NDK r30 / aarch64-linux-android）
# 均用 ${VAR:-默认值} 形式，支持环境变量覆盖 / curl 管道前置变量。
#
# 注意：SDK 用 build-tools 号（37.0.0 / 35.0.2 ...），NDK 用 r 号（r30 / r29 ...），
# 两套版本号体系不同，不能共用一个 $VERSION。

# --- ANDROID_LEVEL_API / ANDROID_API_LEVEL：按 Android API level 自动映射 SDK/NDK 版本 ---
# 两个变量名等价，优先取 ANDROID_LEVEL_API，其次 ANDROID_API_LEVEL；都没有则留空走默认。
# API level 支持 21-37（Android 5.0 - 16+）。
# 关键点：platform（android.jar 等）由 sdkmanager 从 Google 官方源安装，不受第三方仓库
# tag 数量限制，所以 API level 覆盖范围 = sdkmanager 支持的全部 level。
# 这里只把 SDK/NDK 工具包映射到"最接近"的第三方 build-tools/NDK tag：
# 21-28 的旧 level 仓库无对应 tag，统一用最低可用的 29.0.6 / r20；未知 level
# 工具用默认版本，platform 仍按用户给的 level 精确安装。
ANDROID_LEVEL_API="${ANDROID_LEVEL_API:-${ANDROID_API_LEVEL:-}}"
api_sdk=""
api_ndk=""
if [ -n "$ANDROID_LEVEL_API" ]; then
    case "$ANDROID_LEVEL_API" in
        21|22|23|24|25|26|27|28) api_sdk="29.0.6"; api_ndk="r20" ;;  # Android 5.0-9（工具用最低 tag）
        29) api_sdk="29.0.6"; api_ndk="r20" ;;   # Android 10
        30) api_sdk="30.0.5"; api_ndk="r21" ;;   # Android 11
        31) api_sdk="31.0.3"; api_ndk="r23" ;;   # Android 12
        32) api_sdk="32.0.0"; api_ndk="r24" ;;   # Android 12L
        33) api_sdk="33.0.3"; api_ndk="r25" ;;   # Android 13
        34) api_sdk="34.0.5"; api_ndk="r26" ;;   # Android 14
        35) api_sdk="35.0.2"; api_ndk="r27" ;;   # Android 15
        36) api_sdk="36.0.1"; api_ndk="r28" ;;   # Android 16
        37) api_sdk="37.0.0"; api_ndk="r29" ;;   # Android 16+
        *)  api_sdk="35.0.0"; api_ndk="r30" ;;   # 未来 level：工具默认，platform 照装
    esac
fi

# 显式版本优先，其次 API 映射，最后默认值
SDK_VERSION="${SDK_VERSION:-${api_sdk:-35.0.0}}"
NDK_VERSION="${NDK_VERSION:-${api_ndk:-r30}}"

# 架构变体：仓库为每种架构 × libc/系统组合都发布了独立包（SDK 单版本约 97 个，
# NDK 单版本约 388 个资产，含 beta1/beta2/beta3）。
# 架构族：aarch64 / aarch64_be / arm / armeb / armv7 / armv7a / arm64 / arm64e /
#   arm64ec / x86 / x86_64 / x86_64h / i686 / riscv32 / riscv64 / loongarch64 /
#   mips* / powerpc* / s390x / sparc64 / hexagon / thumb* 等。
# 系统/libc 后缀：linux-android / linux-gnu / linux-musl / linux-gnueabi(hf) /
#   linux-musleabi(hf) / netbsd-none / openbsd-none / freebsd-none /
#   w64-mingw32 / apple-darwin 等。
# 显式 TARGET 优先，其次 HOST（一次设两个 TARGET），最后默认 aarch64-linux-android。
HOST="${HOST:-}"
SDK_TARGET="${SDK_TARGET:-${HOST:-aarch64-linux-android}}"
NDK_TARGET="${NDK_TARGET:-${HOST:-aarch64-linux-android}}"

# ===== 下载地址 =====
# ghfast.top 是 GitHub Release 的国内加速中转；若不可用，去掉该前缀即可直连。
# GitHub 原链接（作为基准，镜像逻辑会在其前面拼接加速前缀）
SDK_URL="https://github.com/HomuHomu833/android-sdk-custom/releases/download/$SDK_VERSION/android-sdk-$SDK_TARGET.tar.xz"
NDK_URL="https://github.com/HomuHomu833/android-ndk-custom/releases/download/$NDK_VERSION/android-ndk-$NDK_VERSION-$NDK_TARGET.tar.xz"

# 镜像前缀列表：按顺序尝试，空字符串 = GitHub 直连（最稳，放第一个）。
# 拼接规则：最终 URL = 前缀 + 上面的 GitHub 原链接。
# 某个镜像失效时，调整顺序即可；ghfast.top 目前不可用，保留在末尾以防其恢复。
MIRRORS=(
    ""                              # GitHub 直连
    "https://gh-proxy.com/"
    "https://ghproxy.net/"
    "https://github.moeyy.xyz/"
    "https://gh.llkk.cc/"
    "https://gh-proxy.org/"
    "https://ghp.meta.tl/"
    "https://ghfast.top/"           # 曾失效，保留待恢复
)

# ===== 目录配置 =====
TMP_DIR="$TMPDIR/android-sdk-install"
INSTALL_DIR="${INSTALL_DIR:-$PREFIX/opt}"
SDK_DIR="$INSTALL_DIR/android-sdk"
NDK_DIR="$INSTALL_DIR/android-ndk"

# Java Home - Termux OpenJDK path
JAVA_HOME_DIR="$PREFIX/lib/jvm/java-21-openjdk"

# Shell configuration files
BASHRC="$PREFIX/etc/bash.bashrc"
ZSHRC="$HOME/.zshrc"
FISH_CONFIG="$HOME/.config/fish/config.fish"

# Dependencies（tar.xz 用系统自带的 tar 解压，不再需要 p7zip）
DEPS=("openjdk-21" "gradle" "tar")

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
    exit 1
}

check_dependencies() {
    log_info "Checking dependencies..."

    for dep in "${DEPS[@]}"; do
        if pkg list-installed | grep -q "$dep"; then
            log_info "✓ $dep is installed"
        else
            log_warning "$dep is not installed, installing..."
            pkg install -y "$dep" || log_error "Failed to install $dep"
        fi
    done

    if [ ! -d "$JAVA_HOME_DIR" ]; then
        log_error "Java installation not found at $JAVA_HOME_DIR"
    fi
}

download_file() {
    local github_url="$1"
    local out_file="$2"
    local filename
    filename=$(basename "$github_url")
    local prefix url label

    for prefix in "${MIRRORS[@]}"; do
        url="${prefix}${github_url}"
        if [ -z "$prefix" ]; then
            label="GitHub 直连"
        else
            label="$prefix"
        fi
        log_info "下载 $filename — 尝试镜像: $label"
        # --speed-time/--speed-limit：30 秒内速度低于 10KB/s 视为卡死，快速切换下一个镜像
        if curl -L --fail --connect-timeout 15 --speed-time 30 --speed-limit 10240 "$url" -o "$out_file" && [ -s "$out_file" ]; then
            log_success "下载成功: $label"
            return 0
        fi
        rm -f "$out_file"
        log_warning "镜像不可用或失败: $label"
    done

    log_error "所有镜像均下载失败: $filename"
}

download_and_extract() {
    local url="$1"
    local target_dir="$2"
    local filename=$(basename "$url")
    local tmp_file="$TMP_DIR/$filename"
    local extract_dir="$TMP_DIR/extract-$(basename "$target_dir")"

    log_info "Downloading $filename..."
    download_file "$url" "$tmp_file"

    log_info "Extracting $filename to $target_dir..."
    mkdir -p "$extract_dir"
    tar -xJf "$tmp_file" -C "$extract_dir" || log_error "Failed to extract $filename"

    # 找到解压出的顶层目录，移动/重命名到目标位置（兼容包内目录名差异）
    local top=""
    local d=""
    for d in "$extract_dir"/*/; do
        if [ -d "$d" ]; then top="${d%/}"; break; fi
    done
    [ -n "$top" ] || log_error "No top-level directory found in $filename"

    rm -rf "$target_dir"
    mv "$top" "$target_dir"

    rm -f "$tmp_file"
    rm -rf "$extract_dir"
}

setup_environment() {
    log_info "Setting up environment variables..."

    export ANDROID_HOME="$SDK_DIR"
    export ANDROID_NDK_HOME="$NDK_DIR"
    export ANDROID_NDK_ROOT="$NDK_DIR"
    export JAVA_HOME="$JAVA_HOME_DIR"
    export PATH="$JAVA_HOME/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_NDK_HOME:$PATH"

    detect_shell_and_update
}

detect_shell_and_update() {
    update_shell_config "$BASHRC" "bash"

    if [ -f "$ZSHRC" ]; then
        update_shell_config "$ZSHRC" "zsh"
    fi

    if [ -f "$FISH_CONFIG" ]; then
        update_shell_config "$FISH_CONFIG" "fish"
    fi
}

update_shell_config() {
    local config_file="$1"
    local shell_name="$2"

    # 先读取用户已有的 HOST / ANDROID_LEVEL_API / ANDROID_API_LEVEL，
    # 若配置文件里已设置，保留原值、不覆盖（避免抹掉用户原有设置）。
    local old_host="" old_aal="" old_aal2=""
    if [ -f "$config_file" ]; then
        old_host=$(grep -E "(export +HOST=|set +-x +HOST)" "$config_file" | tail -1 || true)
        old_aal=$(grep -E "(export +ANDROID_LEVEL_API=|set +-x +ANDROID_LEVEL_API)" "$config_file" | tail -1 || true)
        old_aal2=$(grep -E "(export +ANDROID_API_LEVEL=|set +-x +ANDROID_API_LEVEL)" "$config_file" | tail -1 || true)
    fi

    remove_existing_env "$config_file" "$shell_name"

    echo "" >> "$config_file"
    echo "# Android SDK and NDK paths" >> "$config_file"

    if [ "$shell_name" = "fish" ]; then
        echo "set -x ANDROID_HOME \"$SDK_DIR\"" >> "$config_file"
        echo "set -x ANDROID_NDK_HOME \"$NDK_DIR\"" >> "$config_file"
        echo "set -x ANDROID_NDK_ROOT \"$NDK_DIR\"" >> "$config_file"
        echo "set -x JAVA_HOME \"$JAVA_HOME_DIR\"" >> "$config_file"
        echo "set -x PATH \"\$JAVA_HOME/bin\" \$PATH" >> "$config_file"
        echo "set -x PATH \"\$ANDROID_HOME/cmdline-tools/latest/bin\" \$PATH" >> "$config_file"
        echo "set -x PATH \"\$ANDROID_HOME/platform-tools\" \$PATH" >> "$config_file"
        echo "set -x PATH \"\$ANDROID_NDK_HOME\" \$PATH" >> "$config_file"
    else
        echo "export ANDROID_HOME=\"$SDK_DIR\"" >> "$config_file"
        echo "export ANDROID_NDK_HOME=\"$NDK_DIR\"" >> "$config_file"
        echo "export ANDROID_NDK_ROOT=\"$NDK_DIR\"" >> "$config_file"
        echo "export JAVA_HOME=\"$JAVA_HOME_DIR\"" >> "$config_file"
        echo "export PATH=\"\$JAVA_HOME/bin:\$ANDROID_HOME/cmdline-tools/latest/bin:\$ANDROID_HOME/platform-tools:\$ANDROID_NDK_HOME:\$PATH\"" >> "$config_file"
    fi

    # 持久化 HOST / ANDROID_LEVEL_API：原有值优先，否则写本次会话的值。
    local line
    if [ -n "$old_host" ]; then
        echo "$old_host" >> "$config_file"
    elif [ -n "$HOST" ]; then
        if [ "$shell_name" = "fish" ]; then echo "set -x HOST \"$HOST\"" >> "$config_file"
        else echo "export HOST=\"$HOST\"" >> "$config_file"; fi
    fi
    if [ -n "$old_aal" ]; then
        echo "$old_aal" >> "$config_file"
    elif [ -n "$old_aal2" ]; then
        echo "$old_aal2" >> "$config_file"
    elif [ -n "$ANDROID_LEVEL_API" ]; then
        if [ "$shell_name" = "fish" ]; then echo "set -x ANDROID_LEVEL_API \"$ANDROID_LEVEL_API\"" >> "$config_file"
        else echo "export ANDROID_LEVEL_API=\"$ANDROID_LEVEL_API\"" >> "$config_file"; fi
    fi

    log_info "Updated $config_file with Android and Java environment variables"
}

remove_existing_env() {
    local config_file="$1"
    local shell_name="$2"

    if [ ! -f "$config_file" ]; then
        return 0
    fi

    # 清掉 HOST / ANDROID_LEVEL_API / ANDROID_API_LEVEL 的旧行，
    # 由 update_shell_config 用「先读取的原值」原样写回一次，避免重复/覆盖。
    grep -v -E "ANDROID_(HOME|NDK_HOME|NDK_ROOT|LEVEL_API|API_LEVEL)|^export +HOST=|^set +-x +HOST|JAVA_HOME|Android SDK and NDK paths|\$(ANDROID_HOME|JAVA_HOME|ANDROID_NDK)" "$config_file" > "${config_file}.tmp"
    mv "${config_file}.tmp" "$config_file"
}

verify_installation() {
    log_info "Verifying installation..."

    if [ -d "$SDK_DIR" ] && [ -d "$NDK_DIR" ] && [ -d "$JAVA_HOME_DIR" ]; then
        log_success "Android SDK, NDK and Java installed successfully!"

        echo ""
        echo -e "${GREEN}Installation Summary:${NC}"
        echo "SDK version: $SDK_VERSION  ($SDK_TARGET)"
        echo "NDK version: $NDK_VERSION  ($NDK_TARGET)"
        echo "Android SDK: $SDK_DIR"
        echo "Android NDK: $NDK_DIR"
        echo "Java Home: $JAVA_HOME_DIR"
        echo ""
        echo -e "${YELLOW}Please restart the shell or run:${NC}"
        echo "source $BASHRC"
        echo ""
        echo -e "${YELLOW}To verify, run:${NC}"
        echo "sdkmanager --list"
        echo "ndk-build --version"
        echo "java -version"
    else
        log_error "Installation verification failed"
        echo "SDK exists: $( [ -d "$SDK_DIR" ] && echo "Yes" || echo "No" )"
        echo "NDK exists: $( [ -d "$NDK_DIR" ] && echo "Yes" || echo "No" )"
        echo "Java exists: $( [ -d "$JAVA_HOME_DIR" ] && echo "Yes" || echo "No" )"
    fi
}

# 用包自带的 sdkmanager 从 Google 官方源补装 platform（android.jar 等）。
# 这是 API level 支持更全面的关键：platform 不依赖第三方 tag，直接按 level 装。
install_platform() {
    [ -n "$ANDROID_LEVEL_API" ] || return 0
    # ASI_NO_USE_SDKMANAGER: 设置后完全跳过 sdkmanager（不装 platform、不跑 licenses）
    if [ -n "${ASI_NO_USE_SDKMANAGER:-}" ]; then
        log_info "ASI_NO_USE_SDKMANAGER 已设置，跳过 sdkmanager/platform 安装"
        return 0
    fi
    local sdkmanager="$SDK_DIR/cmdline-tools/latest/bin/sdkmanager"
    if [ ! -x "$sdkmanager" ]; then
        log_warning "sdkmanager not found at $sdkmanager, skip platform install"
        return 0
    fi
    log_info "Installing platform android-$ANDROID_LEVEL_API via sdkmanager..."
    if printf 'y\n%.0s' {1..100} | "$sdkmanager" --sdk_root="$SDK_DIR" --licenses >/dev/null 2>&1 \
       && printf 'y\n' | "$sdkmanager" --sdk_root="$SDK_DIR" "platforms;android-$ANDROID_LEVEL_API"; then
        log_success "platform android-$ANDROID_LEVEL_API installed"
    else
        log_warning "platform install failed (network?) — you can retry manually:"
        log_warning "  sdkmanager --sdk_root=$SDK_DIR \"platforms;android-$ANDROID_LEVEL_API\""
    fi
}

cleanup() {
    log_info "Cleaning up temporary files..."
    rm -rf "$TMP_DIR"
}

main() {
    echo -e "${GREEN}Android SDK and NDK Installer${NC}"
    echo "======================================"
    echo "SDK: $SDK_VERSION ($SDK_TARGET)"
    echo "NDK: $NDK_VERSION ($NDK_TARGET)"

    mkdir -p "$TMP_DIR"
    check_dependencies
    mkdir -p "$INSTALL_DIR"

    if [ -d "$SDK_DIR" ]; then
        log_warning "Removing existing Android SDK..."
        rm -rf "$SDK_DIR"
    fi

    if [ -d "$NDK_DIR" ]; then
        log_warning "Removing existing Android NDK..."
        rm -rf "$NDK_DIR"
    fi

    download_and_extract "$SDK_URL" "$SDK_DIR"
    download_and_extract "$NDK_URL" "$NDK_DIR"

    setup_environment
    install_platform
    verify_installation
    cleanup

    log_success "Installation completed successfully!"
}

main "$@"

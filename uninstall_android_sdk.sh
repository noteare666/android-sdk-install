#!/bin/bash

# Android SDK and NDK uninstaller (Termux)
# 删除 SDK/NDK 目录，并清理 shell 配置中的环境变量。
set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

INSTALL_DIR="$PREFIX/opt"
SDK_DIR="$INSTALL_DIR/android-sdk"
NDK_DIR="$INSTALL_DIR/android-ndk"

BASHRC="$PREFIX/etc/bash.bashrc"
ZSHRC="$HOME/.zshrc"
FISH_CONFIG="$HOME/.config/fish/config.fish"

remove_existing_env() {
    local config_file="$1"

    if [ ! -f "$config_file" ]; then
        return 0
    fi

    grep -v -E "ANDROID_(HOME|NDK_HOME|NDK_ROOT)|JAVA_HOME|Android SDK and NDK paths|\$(ANDROID|JAVA)" "$config_file" > "${config_file}.tmp"
    mv "${config_file}.tmp" "$config_file"
    log_info "Cleaned environment variables from $config_file"
}

main() {
    echo -e "${GREEN}Android SDK and NDK Uninstaller${NC}"
    echo "======================================"

    if [ -d "$SDK_DIR" ]; then
        log_warning "Removing $SDK_DIR"
        rm -rf "$SDK_DIR"
    else
        log_info "Android SDK not found, skipping"
    fi

    if [ -d "$NDK_DIR" ]; then
        log_warning "Removing $NDK_DIR"
        rm -rf "$NDK_DIR"
    else
        log_info "Android NDK not found, skipping"
    fi

    remove_existing_env "$BASHRC"
    [ -f "$ZSHRC" ] && remove_existing_env "$ZSHRC"
    [ -f "$FISH_CONFIG" ] && remove_existing_env "$FISH_CONFIG"

    log_success "Uninstall completed. Restart the shell or run: source $BASHRC"
}

main "$@"

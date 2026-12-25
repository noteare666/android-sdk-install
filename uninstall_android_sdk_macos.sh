#!/bin/bash

# Android SDK / NDK uninstaller for macOS
# 远程直跑：
#   curl -kfsSL https://raw.githubusercontent.com/noteare666/android-sdk-install/main/uninstall_android_sdk_macos.sh | bash
set -e

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'

INSTALL_DIR="${INSTALL_DIR:-$HOME/android-sdk}"
SDK_DIR="$INSTALL_DIR/android-sdk"
NDK_DIR="$INSTALL_DIR/android-ndk"
ZSHRC="$HOME/.zshrc"
BASH_PROFILE="$HOME/.bash_profile"

echo -e "${GREEN}Android SDK / NDK Uninstaller for macOS${NC}"
echo "安装目录: $INSTALL_DIR"

for d in "$SDK_DIR" "$NDK_DIR"; do
    if [ -d "$d" ]; then
        echo -e "${YELLOW}删除 $d${NC}"
        rm -rf "$d"
    else
        echo -e "${BLUE}未找到，跳过: $d${NC}"
    fi
done

for cfg in "$ZSHRC" "$BASH_PROFILE"; do
    if [ -f "$cfg" ]; then
        grep -v -E "ANDROID_(HOME|NDK_HOME|NDK_ROOT)|Android SDK and NDK paths|\$(ANDROID_HOME|ANDROID_NDK)" \
            "$cfg" > "${cfg}.tmp" || true
        mv "${cfg}.tmp" "$cfg"
        echo -e "${BLUE}已清理 $cfg${NC}"
    fi
done

echo -e "${GREEN}卸载完成，重开终端生效。${NC}"

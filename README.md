# Termux Android SDK / NDK 安装脚本

在 Termux（Android aarch64）里安装 Android SDK 和 NDK 的一键脚本。

## 立即使用

脚本支持用环境变量配置，所以可以把脚本放到网上、本地零文件直接跑。下面两种写法任选其一。

### 写法一：先 export 配置，再 curl 直跑

```bash
export SDK_VERSION=35.0.0 NDK_VERSION=r30
export SDK_TARGET=aarch64-linux-android NDK_TARGET=aarch64-linux-android

curl -kfsSL https://raw.githubusercontent.com/noteare666/android-sdk-install/main/install_android_sdk.sh | bash
```

`export` 出的变量会传给管道右侧的 `bash`，脚本里的 `${VAR:-默认值}` 就能读到。

### 写法二：管道前置变量，一行搞定

```bash
curl -kfsSL https://raw.githubusercontent.com/noteare666/android-sdk-install/main/install_android_sdk.sh \
  | SDK_VERSION=35.0.2 NDK_VERSION=r29 \
    SDK_TARGET=aarch64-linux-android NDK_TARGET=aarch64-linux-android bash
```

注意变量必须放在右侧 `bash` 前面（即 `... | VAR=VALUE bash`），这样才是给 `bash` 进程设环境；写成 `VAR=VALUE curl ... | bash` 变量只作用于 curl，右侧 bash 读不到。

说明：

- `-k` 忽略证书问题，网络正常时可去掉；`raw.githubusercontent.com` 可换成 `rawtextgithub.com` 之类的 raw 加速域名。
- 不设任何变量时全部走脚本内的默认值（`35.0.0` / `r30` / `aarch64-linux-android`）。
- 卸载也可远程直跑：`curl -kfsSL https://raw.githubusercontent.com/noteare666/android-sdk-install/main/uninstall_android_sdk.sh | bash`。

## 来源与致谢

- 安装脚本改编自 [Keyaru-code/android-sdk-termux](https://github.com/Keyaru-code/android-sdk-termux) 的 `android-sdk.sh`（MIT）。
- 二进制包来自 [HomuHomu833/android-sdk-custom](https://github.com/HomuHomu833/android-sdk-custom) 与 [HomuHomu833/android-ndk-custom](https://github.com/HomuHomu833/android-ndk-custom)（均为 MIT）。
- 相比原版：SDK 与 NDK 换成两个独立仓库、可选多版本，包格式从 `.7z` 改为 `.tar.xz`，因此解压改用 `tar`，并去掉了 `p7zip` 依赖。

## 版本配置

三种配置方式，优先级从高到低：

1. **直接给版本**：`SDK_VERSION` / `NDK_VERSION` / `SDK_TARGET` / `NDK_TARGET`
2. **给 API level**：`ANDROID_LEVEL_API` 或 `ANDROID_API_LEVEL`（两者等价，任一生效）→ 自动映射 SDK/NDK 版本；`HOST` 一次设两个 TARGET
3. **都不给** → 默认 SDK 35.0.0 / NDK r30 / aarch64-linux-android

环境变量未设置时走默认值。变量用 `${VAR:-默认值}` 形式，支持 `export`、`curl ... | VAR=VALUE bash`、PowerShell `$env:VAR="..."` 三种方式覆盖。

```bash
ANDROID_LEVEL_API=31       # 或 ANDROID_API_LEVEL=31；21-37 全支持
HOST=aarch64-linux-android # 一次设 SDK/NDK 两个 TARGET
INSTALL_DIR=$PREFIX/opt    # 可指定安装根目录，默认 $PREFIX/opt
```

### API level → SDK/NDK 映射（21-37）

| API | Android | SDK(build-tools) | NDK |
|----:|---|---|---|
| 21-28 | 5.0-9 | 29.0.6 | r20 |
| 29 | 10 | 29.0.6 | r20 |
| 30 | 11 | 30.0.5 | r21 |
| 31 | 12 | 31.0.3 | r23 |
| 32 | 12L | 32.0.0 | r24 |
| 33 | 13 | 33.0.3 | r25 |
| 34 | 14 | 34.0.5 | r26 |
| 35 | 15 | 35.0.2 | r27 |
| 36 | 16 | 36.0.1 | r28 |
| 37 | 16+ | 37.0.0 | r29 |

**platform 自动补装（API 支持更全面的关键）**：SDK 包自带 `build-tools/` + `platform-tools/` + `cmdline-tools/`，但不含 `platforms/`。设置 `ANDROID_LEVEL_API` 时，脚本会用包内 `cmdline-tools/latest/bin/sdkmanager` 从 **Google 官方源**安装 `platforms;android-<level>`，所以 platform 不受第三方仓库 tag 数量限制，覆盖 sdkmanager 支持的全部 level。`build-tools` 则由所选工具包版本决定（如 API 31 的包自带 build-tools 31.0.0）。

这些变量都支持环境变量覆盖（脚本里是 `${VAR:-默认值}` 形式），例如：

```bash
SDK_VERSION=35.0.2 NDK_VERSION=r29 bash install_android_sdk.sh
```

因为变量是 `${VAR:-默认值}` 形式，也支持从远程直跑时用管道前置环境变量覆盖（无需先把脚本存到本地）：

```bash
curl -kfsSL https://raw.githubusercontent.com/noteare666/android-sdk-install/main/install_android_sdk.sh \
  | SDK_VERSION=35.0.2 NDK_VERSION=r29 bash
```

说明：`VAR=VALUE bash` 里的 `VAR=VALUE` 是给 `bash` 进程设置的环境变量，脚本里的 `${VAR:-默认值}` 会优先取它；`-k` 用于忽略证书问题（若网络环境正常可去掉）。`rawtextgithub.com` 之类的 raw 加速域名也可替换上面的 `raw.githubusercontent.com`。

仓库为**每种架构 × libc/系统**组合都发布了独立包，数量远超几种：SDK 单版本约 97 个包，NDK 单版本约 388 个资产（含 beta1/beta2/beta3 变体）。

- 架构族：aarch64、aarch64_be、arm、armeb、armv7、armv7a、arm64、arm64e、arm64ec、x86、x86_64、x86_64h、i686、riscv32、riscv64、loongarch64、mips、mipsel、mips64、mips64el、powerpc、powerpc64、powerpc64le、s390x、sparc64、hexagon、thumb、thumbeb 等
- 系统/libc 后缀：linux-android、linux-gnu、linux-musl、linux-gnueabi(hf)、linux-musleabi(hf)、netbsd-none、openbsd-none、freebsd-none、w64-mingw32、apple-darwin 等

`SDK_TARGET` / `NDK_TARGET` 只填「架构+系统」那一段，即资产名 `android-sdk-<TARGET>.tar.xz` / `android-ndk-<版本>-<TARGET>.tar.xz` 里的 `<TARGET>`，例如 `aarch64-linux-android`、`x86_64-linux-musl`、`riscv64-linux-gnu`。必须与对应 release 里的实际资产名一致；Termux/bionic 默认是 `aarch64-linux-android`。

## 用法

```bash
bash install_android_sdk.sh
```

依赖：`openjdk-21`、`gradle`、`tar`（脚本会自动用 `pkg` 安装缺失项）。

远程直跑（Termux / Linux）：

```bash
curl -kfsSL https://gh-proxy.com/https://raw.githubusercontent.com/noteare666/android-sdk-install/main/install_android_sdk.sh \
  | ANDROID_LEVEL_API=31 bash
```

### Windows（PowerShell，支持 irm | iex）

`install_android_sdk.ps1` 是 Windows 版，变量用 `$env:VAR` 设置，远程一行直跑：

```powershell
$env:ANDROID_API_LEVEL = "31"
$env:HOST = "x86_64-w64-mingw32"
irm https://raw.githubusercontent.com/noteare666/android-sdk-install/main/install_android_sdk.ps1 | iex
```

也可直接指定版本和目录：

```powershell
$env:SDK_VERSION = "31.0.3"; $env:NDK_VERSION = "r23"
$env:INSTALL_DIR = "D:\android-sdk"
irm https://raw.githubusercontent.com/noteare666/android-sdk-install/main/install_android_sdk.ps1 | iex
```

Windows 包是 `.7z`（脚本自动识别），解压需要 7-Zip 或 Windows 10+ 自带 tar；platform 同样由包内 sdkmanager 从 Google 源补装。环境变量写入「用户」级别，重开终端生效。

### macOS（Apple Silicon / Intel）

`install_android_sdk_macos.sh` 与 `uninstall_android_sdk_macos.sh` 是 macOS 专用版，兼容系统自带 bash 3.2：

```bash
curl -kfsSL https://raw.githubusercontent.com/noteare666/android-sdk-install/main/install_android_sdk_macos.sh \
  | ANDROID_API_LEVEL=31 bash
```

- `HOST` 默认按 `uname -m` 自动选 `arm64-apple-darwin`（Apple Silicon）或 `x86_64-apple-darwin`（Intel）；也可指定 `arm64e-apple-darwin` / `x86_64h-apple-darwin`
- 包格式为 `.tar.xz`，系统自带 tar 或 `xz` 均可解压
- `INSTALL_DIR` 默认 `$HOME/android-sdk`，可指定
- 环境变量写入 `~/.zshrc`，`~/.bash_profile` 存在时也会写；同样保留 HOST/AAL 原有值
- platform 由包内 sdkmanager 补装（需 `java`，可用 `brew install openjdk@21`）

卸载：

```bash
curl -kfsSL https://raw.githubusercontent.com/noteare666/android-sdk-install/main/uninstall_android_sdk_macos.sh | bash
```

### 跳过 sdkmanager（ASI_NO_USE_SDKMANAGER）

设置 `ASI_NO_USE_SDKMANAGER`（任意非空值）会**完全跳过** sdkmanager：不跑 licenses、不装 platform。适用于离线环境或不想联网装 platform 的场景。三个安装脚本（Termux `.sh` / Windows `.ps1` / macOS `_macos.sh`）都支持：

```bash
# Termux / Linux
ASI_NO_USE_SDKMANAGER=1 ANDROID_LEVEL_API=31 bash install_android_sdk.sh
```

```powershell
# Windows
$env:ASI_NO_USE_SDKMANAGER = "1"; $env:ANDROID_API_LEVEL = "31"
irm https://raw.githubusercontent.com/noteare666/android-sdk-install/main/install_android_sdk.ps1 | iex
```

注意：跳过后 `platforms/android-XX` 不存在（SDK 包本身不含 platform），需要时再手动用 sdkmanager 安装。

安装路径与环境变量：

- SDK：`$PREFIX/opt/android-sdk` → `ANDROID_HOME`
- NDK：`$PREFIX/opt/android-ndk` → `ANDROID_NDK_HOME` / `ANDROID_NDK_ROOT`
- 环境变量写入 `$PREFIX/etc/bash.bashrc`、`~/.zshrc`、`~/.config/fish/config.fish`（存在才会写）
- `HOST` / `ANDROID_LEVEL_API` / `ANDROID_API_LEVEL` 也会持久化到上述配置；写入前会检查是否已有同名变量，**已有的原值会被保留、不被本次运行覆盖**，没有才写入本次值

安装后执行 `source $PREFIX/etc/bash.bashrc` 或重开终端生效。

验证：

```bash
sdkmanager --list
ndk-build --version
java -version
```

## 卸载

```bash
bash uninstall_android_sdk.sh
```

会删除 SDK/NDK 目录并清理各 shell 配置里的环境变量。

Windows（PowerShell，`INSTALL_DIR` 需与安装时一致）：

```powershell
$env:INSTALL_DIR = "D:\android-sdk"   # 与安装时一致，默认 $HOME\android-sdk
irm https://raw.githubusercontent.com/noteare666/android-sdk-install/main/uninstall_android_sdk.ps1 | iex
```

会删除 SDK/NDK 目录，并清理用户级 `ANDROID_HOME` / `ANDROID_NDK_HOME` / `ANDROID_NDK_ROOT` 及 Path 里的相关条目。

## 注意事项

- 仅支持 aarch64 设备，其他架构的预编译包不存在。
- 下载会自动按顺序尝试脚本顶部 `MIRRORS` 列表里的多个 GitHub 加速镜像（GitHub 直连排第一，后面是各代理镜像），哪个成功用哪个、卡住会自动切换。某个镜像失效时，直接从列表删除或调整顺序即可。
- 下载约 150–220 MB（SDK）+ 160–190 MB（NDK），请留足空间与流量。
- 本脚本及文档按 MIT 许可证发布，详见 `LICENSE`。

## 附录：全部 97 个 TARGET（架构 × 系统/libc）

由 GitHub API 实测 SDK 仓库 `37.0.0` release 的 97 个资产名解析得出；NDK 仓库的 TARGET 集合与之完全相同。`SDK_TARGET` / `NDK_TARGET` 只能填这里的值。

| # | TARGET | # | TARGET | # | TARGET |
|---:|---|---:|---|---:|---|
| 1 | `aarch64-freebsd-none` | 2 | `aarch64-linux-android` | 3 | `aarch64-linux-gnu` |
| 4 | `aarch64-linux-musl` | 5 | `aarch64-netbsd-none` | 6 | `aarch64-openbsd-none` |
| 7 | `aarch64-w64-mingw32` | 8 | `aarch64_be-linux-gnu` | 9 | `aarch64_be-linux-musl` |
| 10 | `aarch64_be-netbsd-none` | 11 | `arm-freebsd-eabihf` | 12 | `arm-linux-gnueabi` |
| 13 | `arm-linux-gnueabihf` | 14 | `arm-linux-musleabi` | 15 | `arm-linux-musleabihf` |
| 16 | `arm-netbsd-eabi` | 17 | `arm-netbsd-eabihf` | 18 | `arm-openbsd-eabi` |
| 19 | `arm64-apple-darwin` | 20 | `arm64e-apple-darwin` | 21 | `arm64ec-w64-mingw32` |
| 22 | `armeb-linux-gnueabi` | 23 | `armeb-linux-gnueabihf` | 24 | `armeb-linux-musleabi` |
| 25 | `armeb-linux-musleabihf` | 26 | `armeb-netbsd-eabi` | 27 | `armeb-netbsd-eabihf` |
| 28 | `armv7-w64-mingw32` | 29 | `armv7a-linux-androideabi` | 30 | `hexagon-linux-musl` |
| 31 | `i686-linux-android` | 32 | `i686-w64-mingw32` | 33 | `loongarch64-linux-gnu` |
| 34 | `loongarch64-linux-gnusf` | 35 | `loongarch64-linux-musl` | 36 | `loongarch64-linux-muslf32` |
| 37 | `loongarch64-linux-muslsf` | 38 | `mips-linux-gnueabi` | 39 | `mips-linux-gnueabihf` |
| 40 | `mips-linux-musleabi` | 41 | `mips-linux-musleabihf` | 42 | `mips-netbsd-eabi` |
| 43 | `mips-netbsd-eabihf` | 44 | `mips64-linux-gnuabi64` | 45 | `mips64-linux-muslabi64` |
| 46 | `mips64-openbsd-none` | 47 | `mips64el-linux-gnuabi64` | 48 | `mips64el-linux-muslabi64` |
| 49 | `mips64el-openbsd-none` | 50 | `mipsel-linux-gnueabi` | 51 | `mipsel-linux-gnueabihf` |
| 52 | `mipsel-linux-musleabi` | 53 | `mipsel-linux-musleabihf` | 54 | `mipsel-netbsd-eabi` |
| 55 | `mipsel-netbsd-eabihf` | 56 | `powerpc-linux-musleabi` | 57 | `powerpc-linux-musleabihf` |
| 58 | `powerpc-netbsd-eabihf` | 59 | `powerpc-openbsd-eabihf` | 60 | `powerpc64-freebsd-none` |
| 61 | `powerpc64-linux-musl` | 62 | `powerpc64-openbsd-none` | 63 | `powerpc64le-freebsd-none` |
| 64 | `powerpc64le-linux-gnu` | 65 | `powerpc64le-linux-musl` | 66 | `riscv32-linux-gnu` |
| 67 | `riscv32-linux-musl` | 68 | `riscv32-netbsd-none` | 69 | `riscv64-freebsd-none` |
| 70 | `riscv64-linux-gnu` | 71 | `riscv64-linux-musl` | 72 | `riscv64-netbsd-none` |
| 73 | `riscv64-openbsd-none` | 74 | `s390x-linux-gnu` | 75 | `s390x-linux-musl` |
| 76 | `sparc64-linux-gnu` | 77 | `sparc64-openbsd-none` | 78 | `thumb-linux-musleabi` |
| 79 | `thumb-linux-musleabihf` | 80 | `thumbeb-linux-musleabi` | 81 | `thumbeb-linux-musleabihf` |
| 82 | `x86-freebsd-none` | 83 | `x86-linux-gnu` | 84 | `x86-linux-musl` |
| 85 | `x86-netbsd-none` | 86 | `x86-openbsd-none` | 87 | `x86_64-apple-darwin` |
| 88 | `x86_64-freebsd-none` | 89 | `x86_64-linux-android` | 90 | `x86_64-linux-gnu` |
| 91 | `x86_64-linux-gnux32` | 92 | `x86_64-linux-musl` | 93 | `x86_64-linux-muslx32` |
| 94 | `x86_64-netbsd-none` | 95 | `x86_64-openbsd-none` | 96 | `x86_64-w64-mingw32` |
| 97 | `x86_64h-apple-darwin` |  |  |  |  |

> NDK 资产名形如 `android-ndk-<版本>-<TARGET>.tar.xz`（版本如 `r30`，另有 beta1/2/3 变体）；SDK 资产名形如 `android-sdk-<TARGET>.tar.xz`（少数为 `.7z`）。

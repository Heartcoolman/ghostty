#!/usr/bin/env bash
#
# 构建汉化版并产出可直接上传 GitHub Release 的更新包与 appcast。
#
# 用法:
#   tools/release-zh.sh                # 构建 + 打包 + 签名 + 生成 appcast
#   tools/release-zh.sh --install      # 额外把构建结果装到 /Applications
#
# 产物位于 dist-zh/ ：
#   Ghostty-<版本>.zip   更新包（Sparkle 下载的就是它）
#   appcast.xml          更新源，Info.plist 里的 SUPublicEDKey 与之配对
#
# 发布时把这两个文件都传到同一个 GitHub Release，tag 与版本号一致。
# appcast.xml 必须能通过下面这个地址取到，与 UpdateDelegate.swift 中的
# feedURLString 保持一致：
#   https://github.com/Heartcoolman/ghostty/releases/latest/download/appcast.xml
#
# 前置条件:
#   - 钥匙串中已有 Sparkle EdDSA 私钥（tools 里的 generate_keys 生成）
#   - Xcode（非 Command Line Tools），见 DEVELOPER_DIR
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode-beta.app/Contents/Developer}"
export DEVELOPER_DIR

# Zig 的 http client 与本机 HTTP 代理不兼容（经代理拉依赖会返回 400），
# 这里显式绕开代理。
unset HTTP_PROXY http_proxy HTTPS_PROXY https_proxy || true

SPARKLE_BIN="$(find "$HOME/Library/Developer/Xcode/DerivedData" \
  -path "*artifacts/sparkle/Sparkle/bin" -type d 2>/dev/null | head -1)"
if [ -z "$SPARKLE_BIN" ]; then
  echo "找不到 Sparkle 工具目录，请先在 Xcode 中构建一次以拉取 SPM 依赖" >&2
  exit 1
fi

DIST="$ROOT/dist-zh"
DOWNLOAD_PREFIX="https://github.com/Heartcoolman/ghostty/releases/latest/download/"

echo "==> 构建 Zig 侧 (ReleaseFast)"
zig build -Doptimize=ReleaseFast -Demit-macos-app=false 2>&1 | tail -3 || true

# zig build 内部调起的 xcodebuild 拿不到 DEVELOPER_DIR，xcframework 这步要手动补。
LIB="$(ls -t .zig-cache/o/*/ghostty-internal.a 2>/dev/null | head -1)"
HEADERS="$(ls -td .zig-cache/o/*/ 2>/dev/null | while read -r d; do
  [ -f "$d/ghostty.h" ] && [ -f "$d/module.modulemap" ] && echo "${d%/}" && break
done)"
if [ -z "$LIB" ] || [ -z "$HEADERS" ]; then
  echo "找不到 ghostty-internal.a 或头文件目录，Zig 构建可能失败了" >&2
  exit 1
fi

echo "==> 生成 GhosttyKit.xcframework"
rm -rf macos/GhosttyKit.xcframework
xcodebuild -create-xcframework -library "$LIB" -headers "$HEADERS" \
  -output macos/GhosttyKit.xcframework >/dev/null

# 工程里的 MARKETING_VERSION / CURRENT_PROJECT_VERSION 是占位值（0.1 / 1），
# 官方在 CI 里用构建参数覆盖。这里必须照做：Sparkle 靠 CFBundleVersion 判断
# 有没有新版本，如果它恒为 1，客户端永远检测不到更新。
VERSION="$(awk -F'"' '/\.version = /{print $2; exit}' build.zig.zon | sed 's/-dev$//')"
# 构建号取提交数，跟上游后必然增大，满足 Sparkle 要求的单调递增
BUILD_NUMBER="$(git rev-list --count HEAD)"
[ -n "$VERSION" ] || { echo "无法从 build.zig.zon 解析版本号" >&2; exit 1; }
echo "==> 版本 $VERSION (build $BUILD_NUMBER)"

echo "==> 构建 macOS App (ReleaseLocal)"
(cd macos && xcodebuild -target Ghostty -configuration ReleaseLocal \
  MARKETING_VERSION="$VERSION" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" 2>&1 | tail -3)

APP="$ROOT/macos/build/ReleaseLocal/Ghostty.app"
[ -d "$APP" ] || { echo "构建产物不存在: $APP" >&2; exit 1; }

# 注意：这之后绝不能再改 Info.plist。代码签名覆盖 Info.plist，任何改写都会让
# 签名失效，generate_appcast 会以 errSecCSInfoPlistFailed(-67030) 拒收整个包。
# 版本号靠上面的构建参数注入，那发生在签名之前，是安全的。
ACTUAL_BUILD="$(plutil -extract CFBundleVersion raw "$APP/Contents/Info.plist")"
if [ "$ACTUAL_BUILD" != "$BUILD_NUMBER" ]; then
  echo "CFBundleVersion 注入失败（期望 ${BUILD_NUMBER}，实际 ${ACTUAL_BUILD}）" >&2
  exit 1
fi

# 汉化资源必须在，否则等于发了个英文版
[ -d "$APP/Contents/Resources/zh-Hans.lproj" ] \
  || { echo "产物缺少 zh-Hans.lproj，汉化未打包进去" >&2; exit 1; }

echo "==> 打包"
rm -rf "$DIST"
mkdir -p "$DIST"
# ditto 保留代码签名与扩展属性，用 zip 命令会破坏签名
ditto -c -k --sequesterRsrc --keepParent "$APP" "$DIST/Ghostty-$VERSION-$BUILD_NUMBER.zip"

echo "==> 签名并生成 appcast"
"$SPARKLE_BIN/generate_appcast" \
  --download-url-prefix "$DOWNLOAD_PREFIX" \
  --link "https://github.com/Heartcoolman/ghostty" \
  -o "$DIST/appcast.xml" \
  "$DIST"

echo
echo "完成，产物在 $DIST ："
ls -lh "$DIST"
echo
echo "下一步：新建 tag 为 v$VERSION-zh 的 GitHub Release，把上面两个文件都作为附件上传。"

if [ "${1:-}" = "--install" ]; then
  echo
  echo "==> 安装到 /Applications"
  if [ -d /Applications/Ghostty.app ]; then
    rm -rf "/Applications/Ghostty.app.prev"
    mv /Applications/Ghostty.app "/Applications/Ghostty.app.prev"
    echo "    旧版本已挪到 /Applications/Ghostty.app.prev"
  fi
  ditto "$APP" /Applications/Ghostty.app
  echo "    已安装。需完全退出 Ghostty 再打开才会生效。"
fi

#!/usr/bin/env bash
# 在 macOS（含 GitHub Actions 的 macos runner）上把本工程编译成「未签名 IPA」。
# 用法：
#   bash scripts/build_ipa.sh
# 可选环境变量：
#   BUNDLE_ID=com.example.app    覆盖 Bundle ID（默认取 project.yml 里的 com.dajiangdong.issueflow）
#   DISPLAY_NAME=大江东处理中心   覆盖桌面显示名
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$PWD"
APP_NAME="DaJiangDong"
SCHEME="DaJiangDong"
BUILD_DIR="$ROOT/build"
BUNDLE_ID="${BUNDLE_ID:-com.dajiangdong.issueflow}"
DISPLAY_NAME="${DISPLAY_NAME:-}"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "未找到 xcodebuild：请在装有 Xcode 的 macOS 上运行，或使用 GitHub Actions 的 macos runner" >&2
  exit 1
fi
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "未找到 xcodegen，请先执行：brew install xcodegen" >&2
  exit 1
fi

# 可选：临时改桌面显示名（只改工作区里的 plist，不会提交回仓库）
if [ -n "$DISPLAY_NAME" ]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName $DISPLAY_NAME" Resources/Info.plist
fi

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

echo "==> 生成 Xcode 工程（xcodegen）"
xcodegen generate --spec project.yml

echo "==> 编译 Release / iphoneos（不签名）"
xcodebuild \
  -project "$APP_NAME.xcodeproj" \
  -scheme "$SCHEME" \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGN_ENTITLEMENTS="" \
  DEVELOPMENT_TEAM="" \
  build

APP_PATH="$BUILD_DIR/DerivedData/Build/Products/Release-iphoneos/$APP_NAME.app"
if [ ! -d "$APP_PATH" ]; then
  echo "未找到编译产物：$APP_PATH" >&2
  exit 1
fi

# 清掉可能残留的签名信息，得到干净的未签名包
rm -rf "$APP_PATH/_CodeSignature" "$APP_PATH/embedded.mobileprovision"

echo "==> 组装 Payload 并压缩为 IPA"
rm -rf "$BUILD_DIR/Payload" "$BUILD_DIR/$APP_NAME-unsigned.ipa"
mkdir -p "$BUILD_DIR/Payload"
cp -R "$APP_PATH" "$BUILD_DIR/Payload/"
(cd "$BUILD_DIR" && zip -qry "$APP_NAME-unsigned.ipa" Payload)

echo "==> 完成"
echo "Bundle ID : $BUNDLE_ID"
echo "IPA       : $BUILD_DIR/$APP_NAME-unsigned.ipa"
ls -lh "$BUILD_DIR/$APP_NAME-unsigned.ipa"

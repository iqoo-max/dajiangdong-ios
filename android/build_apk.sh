#!/usr/bin/env bash
# 无需 Gradle / Android Studio：只用 Android SDK 自带命令行工具（aapt2、d8、zipalign、apksigner）
# 把内置网页壳编译成可直接安装的 APK（调试签名，真机开启「未知来源安装」即可装）。
# 适用于 GitHub Actions 的 ubuntu runner，或任意装了 Android SDK + JDK 17 的 Linux/macOS。
set -euo pipefail

cd "$(dirname "$0")"
ROOT="$PWD"
OUT="$ROOT/build"

APP_ID="com.dajiangdong.issueflow"
VERSION_NAME="1.0.0"
VERSION_CODE="1"
MIN_SDK="24"
TARGET_SDK="35"

SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
if [ ! -d "$SDK" ]; then
  echo "未找到 Android SDK（ANDROID_HOME=$SDK），请在装了 Android SDK 的机器或 CI 上运行" >&2
  exit 1
fi

BT="$(ls -d "$SDK"/build-tools/* | sort -V | tail -n1)"
PLATFORM="$(ls -d "$SDK"/platforms/android-* | grep -E 'android-[0-9]+$' | sort -V | tail -n1)"
ANDROID_JAR="$PLATFORM/android.jar"
AAPT2="$BT/aapt2"
D8="$BT/d8"
ZIPALIGN="$BT/zipalign"
APKSIGNER="$BT/apksigner"

echo "==> 工具链"
echo "    build-tools : $BT"
echo "    platform    : $PLATFORM"
java -version 2>&1 | head -1
javac -version

for t in "$AAPT2" "$D8" "$ZIPALIGN" "$APKSIGNER" "$ANDROID_JAR"; do
  [ -e "$t" ] || { echo "缺少工具或文件：$t" >&2; exit 1; }
done

rm -rf "$OUT"
mkdir -p "$OUT/gen" "$OUT/classes" "$OUT/dex"

echo "==> 1/6 编译资源（aapt2 compile）"
"$AAPT2" compile --dir res -o "$OUT/res.zip"

echo "==> 2/6 链接清单与资源（aapt2 link）"
"$AAPT2" link \
  -o "$OUT/unsigned.apk" \
  -I "$ANDROID_JAR" \
  --manifest AndroidManifest.xml \
  -A assets \
  --java "$OUT/gen" \
  --min-sdk-version "$MIN_SDK" \
  --target-sdk-version "$TARGET_SDK" \
  --version-code "$VERSION_CODE" \
  --version-name "$VERSION_NAME" \
  "$OUT/res.zip"

echo "==> 3/6 编译 Java 源码（javac）"
find java "$OUT/gen" -name '*.java' > "$OUT/sources.txt"
javac -encoding UTF-8 -source 11 -target 11 -nowarn \
  -classpath "$ANDROID_JAR" -d "$OUT/classes" @"$OUT/sources.txt"

echo "==> 4/6 生成 dex（d8）"
find "$OUT/classes" -name '*.class' > "$OUT/classes.txt"
"$D8" --release --lib "$ANDROID_JAR" --min-api "$MIN_SDK" \
  --output "$OUT/dex" @"$OUT/classes.txt"
(cd "$OUT/dex" && zip -q "$OUT/unsigned.apk" classes.dex)

echo "==> 5/6 对齐（zipalign）"
"$ZIPALIGN" -f 4 "$OUT/unsigned.apk" "$OUT/aligned.apk"

echo "==> 6/6 调试签名（apksigner）"
KS="$ROOT/debug.keystore"
if [ ! -f "$KS" ]; then
  KS="$OUT/debug.keystore"
  keytool -genkeypair -v \
    -keystore "$KS" -storepass android -keypass android \
    -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=DaJiangDong Debug, OU=Ops, O=DaJiangDong, L=Hangzhou, C=CN" >/dev/null 2>&1
fi
"$APKSIGNER" sign \
  --ks "$KS" --ks-key-alias androiddebugkey \
  --ks-pass pass:android --key-pass pass:android \
  --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true \
  --out "$OUT/DaJiangDong-android.apk" "$OUT/aligned.apk"

echo "==> 校验"
"$APKSIGNER" verify --verbose --print-certs "$OUT/DaJiangDong-android.apk" | sed -n '1,12p'
"$AAPT2" dump badging "$OUT/DaJiangDong-android.apk" | grep -E "^(package|sdkVersion|targetSdkVersion|application-label|launchable-activity)" | head -8

echo "==> 完成"
echo "APK       : $OUT/DaJiangDong-android.apk"
echo "APP_ID    : $APP_ID"
ls -lh "$OUT/DaJiangDong-android.apk"

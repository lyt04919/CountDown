#!/bin/bash
set -e
cd "$(dirname "$0")"

mkdir -p CountDown.app/Contents/MacOS CountDown.app/Contents/Resources

if [ -f "Resources/AppIcon.icns" ]; then
  cp "Resources/AppIcon.icns" "CountDown.app/Contents/Resources/AppIcon.icns"
fi

APP_PLIST="CountDown.app/Contents/Info.plist"
MARKETING_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_PLIST")"
PREVIOUS_BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP_PLIST")"
BUILD_NUMBER="$((PREVIOUS_BUILD + 1))"

SDK_PATH="$(xcrun --show-sdk-path)"
ARCH="$(uname -m)"
TARGET_TRIPLE="${ARCH}-apple-macosx14.0"

echo "🔨 正在编译原生 SwiftUI 倒数日历主程序 CountDown.app ($TARGET_TRIPLE) ..."
swiftc -O -parse-as-library \
  -sdk "$SDK_PATH" \
  -target "$TARGET_TRIPLE" \
  Sources/CountDown/Models/*.swift \
  Sources/CountDown/Services/*.swift \
  Sources/CountDown/ViewModels/*.swift \
  Sources/CountDown/Views/Components/*.swift \
  Sources/CountDown/Views/*.swift \
  Sources/CountDown/CountDownApp.swift \
  -o CountDown.app/Contents/MacOS/CountDown

echo "🧩 正在编译 macOS 桌面小组件扩展 CountDownWidgetExtension.appex ..."
WIDGET_APPEX="CountDown.app/Contents/PlugIns/CountDownWidgetExtension.appex"
mkdir -p "$WIDGET_APPEX/Contents/MacOS"
mkdir -p "$WIDGET_APPEX/Contents/Resources"

cat << 'EOF' > "$WIDGET_APPEX/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>倒数日历</string>
    <key>CFBundleExecutable</key>
    <string>CountDownWidgetExtension</string>
    <key>CFBundleIdentifier</key>
    <string>com.liyuteng.CountDown.WidgetExtension</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>CountDownWidgetExtension</string>
    <key>CFBundlePackageType</key>
    <string>XPC!</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>NSExtension</key>
    <dict>
        <key>NSExtensionPointIdentifier</key>
        <string>com.apple.widgetkit-extension</string>
    </dict>
</dict>
</plist>
EOF

WIDGET_TMP=".build/widget_intents"
rm -rf "$WIDGET_TMP"
mkdir -p "$WIDGET_TMP"

PROTOCOLS_JSON="$WIDGET_TMP/protocols.json"
echo '["AppEntity","AppEnum","AppIntent","AppIntentsPackage","AppShortcutsProvider","DynamicOptionsProvider","EntityQuery","IntentValueQuery","WidgetConfigurationIntent"]' > "$PROTOCOLS_JSON"

cat << EOF > "$WIDGET_TMP/output_map.json"
{
  "Sources/CountDown/Models/WidgetDataPayload.swift": {
    "object": "$WIDGET_TMP/WidgetDataPayload.o",
    "const-values": "$WIDGET_TMP/WidgetDataPayload.swiftconstvalues"
  },
  "Sources/CountDownWidget/CountDownWidget.swift": {
    "object": "$WIDGET_TMP/CountDownWidget.o",
    "const-values": "$WIDGET_TMP/CountDownWidget.swiftconstvalues"
  }
}
EOF

swiftc -O -parse-as-library \
  -sdk "$SDK_PATH" \
  -target "$TARGET_TRIPLE" \
  -module-name CountDownWidgetExtension \
  -emit-const-values \
  -const-gather-protocols-list "$PROTOCOLS_JSON" \
  -output-file-map "$WIDGET_TMP/output_map.json" \
  -c \
  Sources/CountDown/Models/WidgetDataPayload.swift \
  Sources/CountDownWidget/CountDownWidget.swift

swiftc -O \
  -sdk "$SDK_PATH" \
  -target "$TARGET_TRIPLE" \
  "$WIDGET_TMP/WidgetDataPayload.o" \
  "$WIDGET_TMP/CountDownWidget.o" \
  -o "$WIDGET_APPEX/Contents/MacOS/CountDownWidgetExtension"

METADATA_PROCESSOR="$(xcrun --find appintentsmetadataprocessor 2>/dev/null || true)"
if [ -n "$METADATA_PROCESSOR" ] && [ -x "$METADATA_PROCESSOR" ]; then
  TOOLCHAIN_DIR="$(dirname "$(dirname "$METADATA_PROCESSOR")")"
  printf "%s\n%s\n" \
    "$PWD/Sources/CountDown/Models/WidgetDataPayload.swift" \
    "$PWD/Sources/CountDownWidget/CountDownWidget.swift" > "$WIDGET_TMP/sources.txt"
  printf "%s\n%s\n" \
    "$PWD/$WIDGET_TMP/WidgetDataPayload.swiftconstvalues" \
    "$PWD/$WIDGET_TMP/CountDownWidget.swiftconstvalues" > "$WIDGET_TMP/constvals.txt"

  XCODE_VER="$(xcodebuild -version 2>/dev/null | awk '/Build version/ {print $3}')"
  if [ -z "$XCODE_VER" ]; then
    XCODE_VER="16A242d"
  fi

  "$METADATA_PROCESSOR" \
    --output "$WIDGET_APPEX/Contents/Resources" \
    --toolchain-dir "$TOOLCHAIN_DIR" \
    --module-name CountDownWidgetExtension \
    --sdk-root "$SDK_PATH" \
    --xcode-version "$XCODE_VER" \
    --platform-family macOS \
    --deployment-target 14.0 \
    --target-triple "$TARGET_TRIPLE" \
    --source-file-list "$WIDGET_TMP/sources.txt" \
    --swift-const-vals-list "$WIDGET_TMP/constvals.txt" \
    --force >/dev/null
fi

# 仅替换构建号，保留受 Git 跟踪的主程序 plist 格式。
/usr/bin/sed -i '' -e "/<key>CFBundleVersion<\\/key>/{n;s|<string>[^<]*</string>|<string>$BUILD_NUMBER</string>|;}" "$APP_PLIST"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP_PLIST")" = "$BUILD_NUMBER"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $MARKETING_VERSION" "$WIDGET_APPEX/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$WIDGET_APPEX/Contents/Info.plist"

echo "🔐 正在签名小组件与主应用程序..."
codesign --force --sign - "$WIDGET_APPEX"
codesign --force --deep --sign - CountDown.app

# 刷新 .app 包时间戳并注册小组件与图标到 macOS
touch CountDown.app
pluginkit -a "$WIDGET_APPEX" 2>/dev/null || true
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f -R -trusted CountDown.app 2>/dev/null || true

echo "🧪 正在运行单元测试 AppleSyncTests ..."
swiftc -sdk "$SDK_PATH" -target "$TARGET_TRIPLE" \
  Sources/CountDown/Services/LunarCalendarHelper.swift \
  Sources/CountDown/Services/ChinaHolidayService.swift \
  Sources/CountDown/Models/CountdownModels.swift \
  Sources/CountDown/Models/WidgetDataPayload.swift \
  Sources/CountDown/Models/CalendarScheduleModels.swift \
  Sources/CountDown/Services/AppleSyncLedger.swift \
  Sources/CountDown/Services/AppleSyncPlanner.swift \
  Tests/AppleSyncTests.swift \
  -o .build/AppleSyncTests
./.build/AppleSyncTests

echo "🛡️ 正在运行界面与主题守卫测试 UIGuardTests ..."
swiftc -sdk "$SDK_PATH" -target "$TARGET_TRIPLE" \
  Sources/CountDown/Services/LunarCalendarHelper.swift \
  Sources/CountDown/Services/ChinaHolidayService.swift \
  Sources/CountDown/Models/CountdownModels.swift \
  Sources/CountDown/Models/WidgetDataPayload.swift \
  Sources/CountDown/Models/AppDesignTheme.swift \
  Tests/UIGuardTests.swift \
  -o .build/UIGuardTests
./.build/UIGuardTests "$PWD"

echo "✅ CountDown ${MARKETING_VERSION}（构建 ${BUILD_NUMBER}）编译与测试完成，包含主应用与桌面小组件。"
echo "👉 可直接运行: open CountDown.app"

#!/bin/sh
# Đóng gói StickyLearn.app (ký ad-hoc) vào dist/. Đặt INSTALL=1 để cài vào ~/Applications.
# Dùng:  sh scripts/build-app.sh            -> dist/StickyLearn.app
#        INSTALL=1 sh scripts/build-app.sh  -> build, thoát bản đang chạy, rồi cài
set -eu
cd "$(dirname "$0")/.."

NAME=StickyLearn
BUNDLE_ID=local.minhman.stickylearn
VERSION="${VERSION:-1.0.0}"
CONFIG="${CONFIG:-release}"

swift build -c "$CONFIG"
BIN="$(swift build -c "$CONFIG" --show-bin-path)/$NAME"
APP="dist/$NAME.app"

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp -f "$BIN" "$APP/Contents/MacOS/$NAME"
ICON_KEY=""
if [ -f assets/AppIcon.icns ]; then
  cp -f assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
  ICON_KEY="<key>CFBundleIconFile</key><string>AppIcon</string>"
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleDisplayName</key><string>$NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleExecutable</key><string>$NAME</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.education</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSDocumentsFolderUsageDescription</key><string>Đọc Sổ lỗi trong NHAT-KY.md để không nhắc thẻ trùng lỗi đang chờ kiểm.</string>
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
  <key>NSHumanReadableCopyright</key><string>Dùng cho máy cá nhân của Phạm Khánh Minh Mẫn.</string>
  $ICON_KEY
</dict>
</plist>
PLIST

codesign --force --sign - --identifier "$BUNDLE_ID" "$APP"
echo "Đã build $APP"

if [ "${INSTALL:-0}" = "1" ]; then
  if pgrep -x "$NAME" >/dev/null 2>&1; then
    osascript -e "tell application id \"$BUNDLE_ID\" to quit" >/dev/null 2>&1 || true
    i=0
    while pgrep -x "$NAME" >/dev/null 2>&1 && [ "$i" -lt 20 ]; do sleep 0.5; i=$((i + 1)); done
    pkill -x "$NAME" 2>/dev/null || true
  fi
  mkdir -p "$HOME/Applications"
  ditto "$APP" "$HOME/Applications/$NAME.app"
  echo "Đã cài vào $HOME/Applications/$NAME.app"
fi

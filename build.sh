#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p build
stage=$(mktemp -d "$PWD/build/package.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
app="$stage/注册助手.app"
out="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$out"
cp ATTRIBUTION.md "$out/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleName</key><string>注册助手</string>
<key>CFBundleDisplayName</key><string>注册助手</string>
<key>CFBundleExecutable</key><string>注册助手</string>
<key>CFBundleIdentifier</key><string>app.quickalias.distribution</string>
<key>CFBundleVersion</key><string>82</string>
<key>CFBundleShortVersionString</key><string>8.2</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleIconName</key><string>AppIcon</string>
<key>CFBundleDevelopmentRegion</key><string>zh-Hans</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>NSAppleEventsUsageDescription</key><string>由你主动连接、刷新或开启限时等待，读取系统邮件账户和近期摘要。仅在点选邮件时读取正文。</string>
</dict></plist>
PLIST
xcrun actool "$(pwd)/Assets/AppIcon.icon" --app-icon AppIcon --compile "$out" --output-partial-info-plist "$(pwd)/build/icon.plist" --platform macosx --minimum-deployment-target 26.0 --target-device mac --output-format human-readable-text
cp Assets/Cloud02A.icns "$out/AppIcon.icns"
export MACOSX_DEPLOYMENT_TARGET=26.0
xcrun swiftc -target "$(uname -m)-apple-macosx26.0" -file-prefix-map "$PWD"=. -debug-prefix-map "$PWD"=. -O -j 4 -parse-as-library *.swift -o "$app/Contents/MacOS/注册助手"
helpers="$app/Contents/Helpers"
mkdir -p "$helpers"
xcrun swiftc -target "$(uname -m)-apple-macosx26.0" -D MAIL_READER -O -parse-as-library -file-prefix-map "$PWD"=. MailWire.swift -o "$helpers/MailReader"
codesign --force --sign - "$helpers/MailReader"
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"
archive="注册助手-8.2-macOS-$(uname -m).zip"
(cd "$stage" && /usr/bin/zip -q -X -r "$archive" 注册助手.app)
mv -f "$stage/$archive" "build/$archive"
echo "Created build/$archive"

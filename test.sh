#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p build
stage=$(mktemp -d "$PWD/build/check.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
app="$stage/Checks.app/Contents"
mkdir -p "$app/MacOS" "$app/Helpers"
cat > "$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.signupassistant.tests.$(uuidgen)</string>
<key>CFBundleExecutable</key><string>注册助手</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
target="$(uname -m)-apple-macosx26.0"
xcrun swiftc -target "$target" -D MAIL_READER -D MAIL_FIXTURE -parse-as-library MailWire.swift Fixture.swift -o "$app/Helpers/FixtureReader"
xcrun swiftc -target "$target" -D QUICKALIAS_TESTS -parse-as-library *.swift -o "$app/MacOS/注册助手"
codesign --force --sign - "$app/Helpers/FixtureReader"
codesign --force --sign - "$stage/Checks.app"
"$app/MacOS/注册助手" "$@"

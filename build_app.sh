#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

echo "==> Compilando (release)…"
swift build -c release

APP="ATR.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp .build/release/ATR "$APP/Contents/MacOS/ATR"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>ATR</string>
    <key>CFBundleDisplayName</key>
    <string>ATR Audio Transcription Recorder</string>
    <key>CFBundleIdentifier</key>
    <string>com.cristian.atr</string>
    <key>CFBundleVersion</key>
    <string>1.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleExecutable</key>
    <string>ATR</string>
    <key>LSUIElement</key>
    <true/>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSMicrophoneUsageDescription</key>
    <string>ATR necesita el micrófono para grabar tus llamadas y generar la transcripción.</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>ATR necesita detectar si tienes una pestaña de Google Meet abierta en el navegador.</string>
</dict>
</plist>
PLIST

echo "==> Firmando (ad-hoc)…"
codesign --force --deep --sign - "$APP"

echo "==> Listo: $APP"

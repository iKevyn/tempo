#!/bin/zsh
# Builds "Tempo.app" into ./build (add --install to copy it into /Applications)
set -e
cd "$(dirname "$0")"
ROOT=$PWD
(cd app && swift build -c release)
APP="$ROOT/build/Tempo.app"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp app/.build/release/Tempo "$APP/Contents/MacOS/Tempo"
if [ ! -f build/AppIcon.icns ]; then
  swift tools/icon.swift build/AppIcon.iconset && iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns
fi
cp build/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Tempo</string>
  <key>CFBundleDisplayName</key><string>Tempo</string>
  <key>CFBundleIdentifier</key><string>dev.kevyn.tempo</string>
  <key>CFBundleExecutable</key><string>Tempo</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSLocationUsageDescription</key><string>Para mostrar o tempo onde você está.</string>
  <key>NSLocationWhenInUseUsageDescription</key><string>Para mostrar o tempo onde você está.</string>
</dict></plist>
PL
xattr -cr "$APP"
# Signing: uses a local self-signed identity if present (set SIGN_IDENTITY, default "Kevyn Dev"),
# which keeps macOS privacy permissions across rebuilds. Falls back to ad-hoc signing.
SIGN_ID="${SIGN_IDENTITY:-Kevyn Dev}"
if security find-identity -p codesigning 2>/dev/null | grep -q "$SIGN_ID"; then
  codesign --force --deep -s "$SIGN_ID" "$APP"
else
  codesign --force --deep -s - -r='designated => identifier "dev.kevyn.tempo"' "$APP"
fi

# Optional: ./build.sh --install copies the app into /Applications (quits the running copy first)
if [[ "$1" == "--install" ]]; then
  pkill -x Tempo 2>/dev/null || true
  sleep 0.5
  rm -rf "/Applications/Tempo.app"
  cp -R "$APP" "/Applications/Tempo.app"
  echo "installed: /Applications/Tempo.app"
else
  echo "built: $APP"
  echo "run ./build.sh --install to copy it into /Applications"
fi

#!/bin/bash
# Builds build/Glide.app; with --install, also copies it to /Applications.
# With --universal, builds for Intel as well as Apple silicon.
set -euo pipefail
cd "$(dirname "$0")"
ARCHS=""
[ "${1:-}" != "--universal" ] || ARCHS="--arch arm64 --arch x86_64"
swift build -c release $ARCHS --product Glide
APP=build/Glide.app
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
# AppIcon.icon has separate light and dark colours; this produces Assets.car plus AppIcon.icns for older systems.
xcrun actool Assets/AppIcon.icon --compile "$APP/Contents/Resources" --app-icon AppIcon --platform macosx \
    --minimum-deployment-target 13.0 --output-partial-info-plist build/icon.plist --errors --warnings > build/icon.log || { cat build/icon.log; exit 1; }
cp -R Resources/ru.lproj "$APP/Contents/Resources/"
cp "$(swift build -c release $ARCHS --show-bin-path)/Glide" "$APP/Contents/MacOS/Glide"
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.glide</string>
<key>CFBundleName</key><string>Glide</string>
<key>CFBundleExecutable</key><string>Glide</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>ru</string></array>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleIconName</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.12</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
P
codesign --force --sign - "$APP"
if [ "${1:-}" = "--install" ]; then
    ditto "$APP" /Applications/Glide.app
    APP=/Applications/Glide.app
    # An icon pasted in Finder's Get Info breaks the signature, and macOS then refuses Accessibility access.
    # Change Assets/AppIcon.icon (in Icon Composer) instead.
    codesign --verify --strict "$APP"
fi
echo "Built $APP"

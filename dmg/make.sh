#!/bin/bash
# Builds build/Glide-<version>.dmg for Apple silicon and Intel. Needs create-dmg (brew install create-dmg).
set -euo pipefail
cd "$(dirname "$0")/.."
./build.sh --universal
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" build/Glide.app/Contents/Info.plist)
DMG="build/Glide-$VERSION.dmg"
swift dmg/background.swift build/background.png 1
swift dmg/background.swift build/background@2x.png 2
tiffutil -cathidpicheck build/background.png build/background@2x.png -out build/background.tiff
STAGE=$(mktemp -d)
chmod 755 "$STAGE" # becomes the volume's own permissions
trap 'rm -r "$STAGE"' EXIT
ditto build/Glide.app "$STAGE/Glide.app"
rm -f "$DMG"
create-dmg --volname Glide --volicon build/Glide.app/Contents/Resources/AppIcon.icns --background build/background.tiff \
    --window-size 660 420 --icon-size 128 --text-size 13 --icon Glide.app 170 215 --hide-extension Glide.app \
    --app-drop-link 490 215 --no-internet-enable "$DMG" "$STAGE"
hdiutil verify -quiet "$DMG"
echo "Built $DMG"
shasum -a 256 "$DMG"

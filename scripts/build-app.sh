#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
config=${1:-release}
case "$config" in
    debug) output=.build/debug-app; id=local.cornerfocus.debug ;;
    release) output=dist; id=local.cornerfocus.app ;;
    *) echo "Usage: $0 [release|debug]" >&2; exit 2 ;;
esac
swift build -c "$config" --product CornerFocus
bin=$(swift build -c "$config" --show-bin-path)
app="$output/CornerFocus.app"
mkdir -p "$app/Contents/MacOS"
install -m 755 "$bin/CornerFocus" "$app/Contents/MacOS/CornerFocus"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>CornerFocus</string>
<key>CFBundleIdentifier</key><string>$id</string>
<key>CFBundleName</key><string>CornerFocus</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.1.0</string>
<key>CFBundleVersion</key><string>5</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
# Synced project folders can attach Finder metadata to generated bundles.
if xattr -p com.apple.FinderInfo "$app" >/dev/null 2>&1; then
    xattr -d com.apple.FinderInfo "$app"
fi
codesign --force --sign - "$app"
codesign --verify "$app"
echo "$PWD/$app"

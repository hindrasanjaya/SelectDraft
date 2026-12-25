#!/bin/zsh
set -eu
cd "${0:A:h}"
destination="$HOME/Applications"
case "${1:-}" in
    --build-only) destination="$PWD/.build" ;;
    "") ;;
    *) echo "Usage: ./build.sh [--build-only]" >&2; exit 2 ;;
esac
app="$destination/SelectDraft.app"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
bundle="$stage/SelectDraft.app"
mkdir -p "$bundle/Contents/MacOS" "$destination"
mkdir -p "$stage/SelectDraft.iconset" "$bundle/Contents/Resources"
swift Icon.swift "$stage"
iconutil -c icns "$stage/SelectDraft.iconset" -o "$bundle/Contents/Resources/SelectDraft.icns"
cp "$stage/MenuTemplate.png" "$bundle/Contents/Resources/"
swiftc -O -target "$(uname -m)-apple-macos13.0" Draft.swift Current.swift main.swift -o "$bundle/Contents/MacOS/SelectDraft"
cat > "$bundle/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>org.selectdraft.SelectDraft</string>
<key>CFBundleName</key><string>SelectDraft</string>
<key>CFBundleExecutable</key><string>SelectDraft</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>SelectDraft.icns</string>
<key>CFBundleVersion</key><string>3</string>
<key>CFBundleShortVersionString</key><string>1.2</string>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
PLIST
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
if [[ -z "${1:-}" ]] && pgrep -x SelectDraft >/dev/null; then
    echo "Quit SelectDraft before installing." >&2
    exit 1
fi
ditto "$bundle" "$app"
codesign --verify --strict "$app"

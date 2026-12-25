#!/bin/zsh
set -eu
cd "${0:A:h}"
destination="$HOME/Applications"
replace=false
case "${1:-}" in
    --build-only) destination="$PWD/.build" ;;
    --update-helper) replace=true ;;
    "") ;;
    *) echo "Usage: ./build.sh [--build-only | --update-helper]" >&2; exit 2 ;;
esac
if [[ "${1:-}" != --build-only ]] && pgrep -x SelectDraft >/dev/null; then
    echo "Quit SelectDraft before installing." >&2
    exit 1
fi
mkdir -p "$destination"
stage=$(mktemp -d "$destination/.selectdraft.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/SelectDraft.iconset"
swift Icon.swift "$stage"
iconutil -c icns "$stage/SelectDraft.iconset" -o "$stage/SelectDraft.icns"
target="$(uname -m)-apple-macos13.0"

build_bundle() {
    local name="$1" executable="$2" version="$3" number="$4"
    shift 4
    local contents="$stage/$name.app/Contents"
    mkdir -p "$contents/MacOS" "$contents/Resources"
    cp "$stage/SelectDraft.icns" "$contents/Resources/"
    if [[ "$name" == SelectDraft ]]; then cp "$stage/MenuTemplate.png" "$contents/Resources/"; fi
    swiftc -O -target "$target" "$@" -o "$contents/MacOS/$executable"
    cat > "$contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>org.selectdraft.$executable</string>
<key>CFBundleName</key><string>$name</string>
<key>CFBundleExecutable</key><string>$executable</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>SelectDraft.icns</string>
<key>CFBundleVersion</key><string>$number</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
PLIST
    codesign --force --sign - "$stage/$name.app"
    codesign --verify --strict "$stage/$name.app"
}

install_bundle() {
    local name="$1" output="$destination/$1.app"
    if [[ -e "$output" ]]; then mv "$output" "$stage/previous-$name.app"; fi
    if ! mv "$stage/$name.app" "$output"; then
        if [[ -e "$stage/previous-$name.app" ]]; then mv "$stage/previous-$name.app" "$output"; fi
        exit 1
    fi
}

helper="$destination/SelectDraft Helper.app"
if [[ "${1:-}" == --build-only && -e "$helper" && "$(plutil -extract CFBundleVersion raw "$helper/Contents/Info.plist")" != 3 ]]; then
    replace=true
fi
if [[ -e "$helper" && "$replace" == false ]]; then
    codesign --verify --strict "$helper"
    [[ "$(plutil -extract CFBundleIdentifier raw "$helper/Contents/Info.plist")" == org.selectdraft.SelectDraftAccess &&
       "$(plutil -extract CFBundleVersion raw "$helper/Contents/Info.plist")" == 3 ]] ||
        { echo "Unexpected helper version. Review before using --update-helper." >&2; exit 1; }
    echo "Keeping installed SelectDraft Helper unchanged."
else
    build_bundle "SelectDraft Helper" SelectDraftAccess 2.0 3 AccessProtocol.swift Bridge.swift Helper/Selection.swift Helper/Editor.swift Helper/main.swift
fi
build_bundle SelectDraft SelectDraft 1.4 7 AccessProtocol.swift Bridge.swift Draft.swift HelperClient.swift Toolbar.swift main.swift
if [[ -d "$stage/SelectDraft Helper.app" ]]; then install_bundle "SelectDraft Helper"; fi
install_bundle SelectDraft

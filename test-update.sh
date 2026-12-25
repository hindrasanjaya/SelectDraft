#!/bin/zsh
set -eu
cd "${0:A:h}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R *.swift Helper build.sh "$work/"
cd "$work"
./build.sh --build-only
app=".build/SelectDraft.app"
helper=".build/SelectDraft Helper.app"
cp -R "$helper" original
before=$(codesign -dr - "$app" 2>&1)
inode=$(stat -f '%i' "$helper/Contents/MacOS/SelectDraftHelper")
# A visible menu change ensures a genuinely different executable.
sed -i '' 's/Try a sample selection/Test updated selection/' main.swift
./build.sh --build-only
[[ "$before" != "$(codesign -dr - "$app" 2>&1)" ]]
[[ "$inode" == "$(stat -f '%i' "$helper/Contents/MacOS/SelectDraftHelper")" ]]
diff -qr original "$helper"
codesign --verify --strict "$helper"
if nm -u "$app/Contents/MacOS/SelectDraft" | grep -E 'AXIsProcessTrusted|AXUIElement|CGEventPostToPid'; then
    echo "Main app contains Accessibility calls" >&2
    exit 1
fi
echo "Main app changed. Helper inode, contents and signature preserved."

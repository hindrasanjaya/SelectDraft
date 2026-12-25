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
inode=$(stat -f '%i' "$helper/Contents/MacOS/SelectDraftAccess")
# Simulate adding an app and changing the destination field rules in the main app.
if grep -Ei 'whatsapp|codex|prosemirror|composer-input' Helper/*.swift AccessProtocol.swift Bridge.swift; then
    echo "App-specific code leaked into the stable helper" >&2
    exit 1
fi
sed -i '' 's/net.whatsapp.WhatsApp/example.chat/g;s/ProseMirror/ExampleEditor/g' Draft.swift
sed -i '' 's/Try a sample selection/Test updated selection/' main.swift
./build.sh --build-only
[[ "$before" != "$(codesign -dr - "$app" 2>&1)" ]]
[[ "$inode" == "$(stat -f '%i' "$helper/Contents/MacOS/SelectDraftAccess")" ]]
diff -qr original "$helper"
codesign --verify --strict "$helper"
if nm -u "$app/Contents/MacOS/SelectDraft" | grep -E 'AXIsProcessTrusted|AXUIElement|CGEventPostToPid'; then
    echo "Main app contains Accessibility calls" >&2
    exit 1
fi
echo "Main app changed. Helper inode, contents and signature preserved."

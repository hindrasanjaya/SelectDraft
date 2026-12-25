# Contributing to SelectDraft

Start with the [installation guide](README.md#install). Use sample text when testing and remove personal information from screenshots.

## How it works

- **SelectDraft.app** owns the popup, mouse gestures, clipboard actions, settings, application activation, selection strategy, editor rules, and draft links.
- **SelectDraft Helper.app** runs while SelectDraft is open. It reads selected text from the front app, detects keyboard selection gestures, and can focus a matching editor and paste. It checks the foreground process and bundle, rejects protected fields, and only pastes when the selection is empty and the clipboard is unchanged. It checks permission in the background and exits when the connection closes.
- The apps use a local Unix socket and check the peer user and executable path. No server or Keychain identity is required. A path check cannot authenticate the publisher of a replacement binary. Review the code you install and keep both bundles protected from modification.

## Adding an integration

Keep app IDs, URL formats, editor markers and selection decisions in `Draft.swift` and the main app. For example, `Integrations.usePointer` chooses a pointer lookup for WhatsApp mouse selections. `Integrations.canCopy` controls which sources may offer Copy on demand. An explicit click is required before sending a Copy shortcut. Other sources read the focused selection by default.

For a destination, activate the target from the main app and pass its PID, bundle ID and an `EditorRule`. Choose specific identifiers or classes and allowed URL schemes. Use `allowNative` for native controls. A rule cannot authorize arbitrary keystrokes. The only shortcuts the helper can issue are Copy and Paste.

Treat `AccessProtocol.swift`, `Bridge.swift` and `Helper/` as stable. Installed copies continue using their compiled protocol. Keep it compatible or plan an explicit migration. Run `./test-update.sh` to simulate changing both an app ID and an editor marker, then check that the helper stays identical.

## Development

Run the tests and build without installing or changing the running app.

```sh
./test.sh
./test-update.sh
./build.sh --build-only
```

The build writes both bundles to `.build/`. Only helpers installed in `~/Applications` accept action requests. The update test runs two builds in a temporary directory, changes the main executable, and checks that the helper remains identical. The unit tests cover URL encoding, editor recognition, and focus decisions.

With the installed app closed, run `~/Applications/SelectDraft.app/Contents/MacOS/SelectDraft --check-helper` to verify connectivity and report the helper’s permission without requesting access.

For a manual check, start from an existing conversation, click Try a sample selection in the menu, then Send to Codex. Verify the two sample lines are in the new chat input, editable, with no submitted message. Repeat using a real selection in TextEdit after granting Accessibility.

For **Current Chat**, focus a conversation outside the input, then use the sample popup. Verify the selection lands in the intended chat and remains unsent. Also check that selected draft text is never replaced.

Issues and pull requests are welcome. Include your macOS version, source app, and steps to reproduce. Use sample text and remove private information from screenshots.

<img src="Preview.png" width="88" alt="SelectDraft icon">

# SelectDraft

Select text on your Mac and turn it into an editable Codex draft. You decide when to send it.

| Popup action | What it does |
| --- | --- |
| Copy | Copies the selection as plain text. |
| Send to Codex | Opens a new Codex draft with the selection filled in. |
| Current Chat | Tries to focus the current chat input and paste at the cursor. If the input is ambiguous, the text stays on the clipboard. |

SelectDraft is an independent Swift menu bar app. It uses your installed Codex desktop app and needs no API key. The integration is experimental and can change with Codex updates.

## Install from source

Requires macOS 13 or later and Xcode Command Line Tools with Swift 6 or later. Run `xcode-select --install` if the tools are missing. Quit any running copy of SelectDraft before installing.

```sh
git clone https://github.com/nsEytgXm/SelectDraft.git
cd SelectDraft
./build.sh
open ~/Applications/SelectDraft.app
```

Open the speech bubble menu and click **Enable Accessibility for SelectDraft Helper…**. In **System Settings → Privacy & Security → Accessibility**, turn on **SelectDraft Helper**. Wait a few seconds and reopen the menu to check for **Accessibility enabled**. Older installations may also show **SelectDraft**. The main app no longer needs that permission.

## Update without replacing the helper

Quit SelectDraft, then run these commands inside the checkout.

```sh
git pull --ff-only
./build.sh
open ~/Applications/SelectDraft.app
```

Keep both apps in `~/Applications`. The installer verifies the existing helper and reuses it. The main app can change while macOS continues to recognize the same helper. A missing helper is installed automatically. macOS can still revoke access, and a fresh installation may need approval.

Only use `./build.sh --update-helper` when intentionally updating the helper, for example after a security fix or a change to current-chat detection. This replaces the helper and may require fresh approval. Check release notes before updating. To uninstall, quit SelectDraft and remove both apps.

### How it works

- **SelectDraft.app** owns the popup, mouse gestures, clipboard actions, settings and new-chat link.
- **SelectDraft Helper.app** runs while SelectDraft is open. It reads selected text from the front app, detects keyboard selection gestures, and focuses and pastes into the current Codex chat. It checks permission in the background and exits when the connection closes.
- The apps use a local Unix socket and check the peer user and executable path. No server or Keychain identity is required. A path check cannot authenticate the publisher of a replacement binary. Review the code you install and keep both bundles protected from modification.

## Use the popup

Drag over text or double-click a word. The popup appears near the pointer in apps that expose selected text through macOS Accessibility. Shift + arrows and Command + A also trigger a check. Click or scroll elsewhere to dismiss. The menu bar speech bubble has Pause, Ignore for the active app, Launch at Login, and Try a sample selection.

## Privacy and limitations

- Each action replaces the clipboard with plain text.
- Send to Codex also replaces the clipboard, then passes an encoded prompt to the installed com.openai.codex app via codex://threads/new in Codex mode. This requests a new editable draft. The new-chat action uses no simulated keystrokes or submission call. Check the selected project before sending. Save any unfinished new-chat draft before opening another one, since Codex controls how drafts are reused.
- Current Chat copies the selection and activates the running Codex app. It uses the window Codex brings forward. If the cursor is elsewhere, SelectDraft looks for a single recognizable chat input in that window and asks macOS to focus it. SelectDraft attempts ⌘V at the cursor only when it recognizes the focused editor and no draft text is selected. It never presses Return. If it cannot recognize the input, click the intended chat input and paste manually. This action does not create a chat or pick a thread by ID.
- The utility does not save selected text to disk. Clipboard managers and the receiving app may retain it. Avoid secrets. Secure fields marked by macOS are skipped.
- Some apps and custom editors do not expose selections. There is no simulated Copy fallback. Very long links may exceed app or system limits. If the draft is empty, the text is still on the clipboard.

## If the sample works but highlighting text does nothing

The sample uses built-in text. Reading a real selection requires Accessibility access.

1. Open the SelectDraft menu. If **Enable Accessibility for SelectDraft Helper…** appears, macOS has not granted access to this running copy.
2. If the switch already looks enabled or toggling it hangs, remove only the SelectDraft Helper entry using **−** in System Settings → Privacy & Security → Accessibility. Leave the app installed and running. Click **Enable Accessibility for SelectDraft Helper…** in SelectDraft’s menu bar menu and approve the new request in System Settings.
3. Wait a few seconds and reopen the menu. **Enable Accessibility for SelectDraft Helper…** should disappear. Choose **Refresh Selection Detection** to reconnect a disconnected helper. Choose **Resume** if paused and make sure **Ignore** is unchecked for the browser.
4. Drag over ordinary text in TextEdit and then a sentence on a webpage. If only the webpage fails, the browser may not expose that selection to macOS.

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

## License

[MIT](LICENSE). SelectDraft is not affiliated with OpenAI.

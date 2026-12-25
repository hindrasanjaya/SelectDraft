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

Click the speech bubble in the menu bar, choose **Enable Accessibility…**, and allow SelectDraft in **System Settings → Privacy & Security → Accessibility**. This gives the app broad permission to read selections and control the focused input. Review the source before granting access. Local builds are ad hoc signed and may need fresh approval after updates.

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

1. Open the SelectDraft menu. If **Enable Accessibility…** appears, macOS has not granted access to this running copy.
2. If the switch already looks enabled or toggling it hangs, remove only the SelectDraft entry using **−** in System Settings → Privacy & Security → Accessibility. Leave the app installed and running. Click **Enable Accessibility…** in SelectDraft’s menu bar menu and approve the new request in System Settings.
3. Wait a few seconds and reopen the menu. **Enable Accessibility…** should disappear. If needed, quit and reopen SelectDraft. Choose **Resume** if paused and make sure **Ignore** is unchecked for the browser.
4. Drag over ordinary text in TextEdit and then a sentence on a webpage. If only the webpage fails, the browser may not expose that selection to macOS.

## Development

Run the tests and build without installing or changing the running app.

```sh
./test.sh
./build.sh --build-only
```

The bundle is written to `.build/SelectDraft.app`. The tests cover URL encoding, editor recognition, and focus decisions. They do not control other apps.

For a manual check, start from an existing conversation, click Try a sample selection in the menu, then Send to Codex. Verify the two sample lines are in the new chat input, editable, with no submitted message. Repeat using a real selection in TextEdit after granting Accessibility.


For **Current Chat**, focus a conversation outside the input, then use the sample popup. Verify the selection lands in the intended chat and remains unsent. Also check that selected draft text is never replaced.

Issues and pull requests are welcome. Include your macOS version, source app, and steps to reproduce. Use sample text and remove private information from screenshots.

## License

[MIT](LICENSE). SelectDraft is not affiliated with OpenAI.

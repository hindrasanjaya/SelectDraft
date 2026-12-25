<p align="center">
  <img src="Preview.png" width="88" alt="SelectDraft app icon">
</p>

<h1 align="center">SelectDraft</h1>

<p align="center">
  Highlight text on your Mac and turn it into an editable Codex draft.<br>
  <strong>You decide when to send it.</strong>
</p>

<p align="center">
  <a href="https://github.com/nsEytgXm/SelectDraft/actions/workflows/check.yml"><img src="https://github.com/nsEytgXm/SelectDraft/actions/workflows/check.yml/badge.svg?branch=main" alt="macOS checks"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-4169e1" alt="MIT license"></a>
</p>

<p align="center">
  <a href="#install">Install</a> · <a href="#update">Update</a> · <a href="#troubleshooting">Troubleshooting</a> · <a href="CONTRIBUTING.md">Contribute</a>
</p>

![Illustration of the SelectDraft toolbar over a highlighted line of Swift code](docs/selection.svg)

SelectDraft is a Swift menu bar app for macOS. It works with your installed Codex desktop app. No API key is required.

## How it works

Drag over text or double-click a word in a supported app. Choose an action near your pointer.

| Action | Result |
| --- | --- |
| **Copy** | Copies the selection as plain text. |
| **Send to Codex** | Opens a new chat with the selection ready to edit. |
| **Current Chat** | Brings Codex forward and tries to paste at the cursor in the open chat. If SelectDraft can’t identify the input safely, the text stays on your clipboard. |

For example, highlight a stack trace, choose **Send to Codex**, then add “Why does this only happen on startup?” before sending.

You can also select with <kbd>Shift</kbd> + arrow keys or <kbd>⌘</kbd> + <kbd>A</kbd>. Click or scroll elsewhere to dismiss the toolbar. Open the speech bubble in the menu bar to pause detection, ignore the active app, or launch at login.

## Install

You’ll need **macOS 13 or later**, Swift 6 or later, and Xcode Command Line Tools. If the tools are missing, run `xcode-select --install` first.

```sh
git clone https://github.com/nsEytgXm/SelectDraft.git
cd SelectDraft
./build.sh
open ~/Applications/SelectDraft.app
```

1. Click the speech bubble in the menu bar and choose **Enable Accessibility for SelectDraft Helper…**
2. Open **System Settings → Privacy & Security → Accessibility** and enable **SelectDraft Helper**. The main app doesn’t need this permission.
3. Wait a few seconds, then reopen the menu. Look for **Accessibility enabled** and try highlighting a sentence in TextEdit.

> [!TIP]
> Choose **Try a sample selection** to preview the toolbar without reading another app. The sample works even before you grant Accessibility access.

## Update

Quit SelectDraft, then run these commands in your local checkout.

```sh
git pull --ff-only
./build.sh
open ~/Applications/SelectDraft.app
```

Normal updates reuse the installed helper so its Accessibility approval can carry over. Keep both apps in `~/Applications`.

> [!IMPORTANT]
> **Upgrading from 1.3.x?** After pulling the latest code, run `./build.sh --update-helper` in place of `./build.sh` once. Reopen SelectDraft and approve Helper 2.0. Replacing the helper changes its signature and may require fresh permission.

## Troubleshooting

<details>
<summary><strong>The sample works, but selecting text does nothing</strong></summary>

Check for **Accessibility enabled** in the menu. Choose **Resume** if paused, uncheck **Ignore** for the source app, and try **Refresh Selection Detection**. Compare a selection in TextEdit with one in the source app. Some browsers and custom editors don’t expose selected text to macOS.

If the Accessibility switch is already on but SelectDraft still asks for access, remove only the **SelectDraft Helper** entry with **−**. Leave the app running, choose **Enable Accessibility for SelectDraft Helper…** again, and approve the new request.

</details>

<details>
<summary><strong>How do I select sent or received WhatsApp messages?</strong></summary>

Drag over the text in a message bubble or double-click a word. If WhatsApp hides the selection, the toolbar may appear even after a drag that selected nothing. Only after you click an action does SelectDraft ask WhatsApp to copy with <kbd>⌘</kbd> + <kbd>C</kbd>. It stops if no fresh text arrives. Check the draft because WhatsApp controls what it copies.

</details>

<details>
<summary><strong>Codex opens but the draft is empty or the wrong window is active</strong></summary>

**Current Chat** uses the window Codex brings forward. It attempts to focus a single matching chat input and avoids replacing selected draft text. If needed, click the intended chat input and press <kbd>⌘</kbd> + <kbd>V</kbd>.

**Send to Codex** uses a new-chat link. Very long selections can exceed link limits. Save unfinished drafts first and check the selected project before sending. Codex updates may change how these integrations work.

</details>

<details>
<summary><strong>How do I uninstall SelectDraft?</strong></summary>

Disable **Launch at Login** if enabled, quit SelectDraft, and remove `SelectDraft.app` and `SelectDraft Helper.app` from `~/Applications`. You can also remove the helper from Accessibility settings.

</details>

## Privacy

Accessibility lets the helper read selected text and control the focused input. SelectDraft skips fields marked as secure and doesn’t save selections to disk. Every toolbar action replaces your clipboard. Clipboard managers and the destination app may retain the text. **Send to Codex** also includes the selection in a local app link. Avoid selecting secrets.

## Contribute

See the [contributor guide](CONTRIBUTING.md) for build checks, manual tests, and how to add an integration without changing the helper. [Report an issue](https://github.com/nsEytgXm/SelectDraft/issues/new) with your macOS version, source app, and steps to reproduce.

[MIT license](LICENSE) · Independent project, unaffiliated with OpenAI.

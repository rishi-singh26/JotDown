# JotDown

A menu bar app for macOS that saves quick notes to Apple Notes.

<img src="Screenshots/popup.png" alt="JotDown popup open below its menu bar icon" width="100%" />

## Features

### Capture

- **Menu bar popup** for dashing off a thought, with no Dock icon in the way. It closes when you move on to another app.
- **Floating window** for longer notes, which you can keep on top of other windows.
- **Global hotkeys** open the popup or the window from any app, and you can change them.
- **Open in window** moves you from the popup to the window in one click.

### Writing

- **Plain text editor** where the first line is styled as the title, as in Apple Notes.
- **One shared draft** in the popup and the window.
- **Drafts are kept** until they are sent, even if you quit or a save fails.
- **Undo and redo**, including changes made in the other editor. Sending or clearing the draft starts a fresh history.
- **Word and character count** as you type.
- **Copy Note** copies the whole draft, and **Clear Draft** asks before erasing it.
- **Fast with long notes.**

### Sending to Apple Notes

- **Send with ⌘S** or the Send button. Notes go to a folder named **JotDown**, in your iCloud account if you have one.
- **Two ways to send:** AppleScript, or an Apple Shortcut which saves quietly in the background.
- **Customisable shortcut:** edit it to send your text anywhere you like.
- **Automatic fallback:** if the shortcut fails, the note is saved directly and you are told.
- **Clear feedback:** a status line shows sending, saved or failed, and a message explains what to fix, with a button to do it.
- **Destination picker** to switch how notes are sent without opening Settings.

### Look and feel

- **Liquid Glass design** on macOS 26, with a matching look on earlier versions.
- **Light and dark mode.**
- **Solid or glass background**, chosen separately for the popup and the window.
- **Nine popup sizes**, made smaller when the screen can't hold one.
- **Text size** from 10 to 30 points, with a system or monospaced font.
- **Toolbar options** to show or hide the destination picker in the popup and in the window.

### Setup and upkeep

- **Welcome guide** which sets up permissions, the shortcut, hotkeys and launch at login in four steps.
- **Permissions page** to see and fix what JotDown may control.
- **Launch at login.**
- **Automatic updates**, or check whenever you like.
- **Help menu** with the welcome guide, website, privacy policy and issue reporting by email.

### Accessibility

**VoiceOver**

- The menu bar item, buttons and controls are named, and the editor's buttons and menu items say their keyboard shortcuts.
- The cursor moves to the note when the popup or window opens, and returns to it after a message is closed.
- Sending, saving, warnings and failures are spoken, as are copying and clearing the draft. Ordinary typing adds no announcements.
- Messages which need your attention take the cursor and are read with their buttons. When asked to confirm, you land on the safe choice.
- The status line and the word count are read as one sentence.
- The destination menu says where notes go and how they are sent, and the pin button says whether it is on.
- The welcome guide announces each step, and the results of permission requests and shortcut verification.
- Settings announce the page you switch to and any row which needs attention. Text size, popup sizes, choices and hotkey recorders are described in words.
- Keyboard symbols are spoken as words, for example "Command S".

**Also**

- **Reduce Transparency** gives the editor’s toolbar controls a solid fill instead of glass.

<img src="Screenshots/window.png" alt="JotDown floating editor window" width="100%" />

## Requirements

- macOS 14.0 or later
- Apple Notes

## Keyboard shortcuts

| Action | Shortcut |
|---|---|
| Show or hide the menu bar popup | ⌘⇧J |
| Open the JotDown window | ⌘⌥J |
| Send to Notes | ⌘S |
| Copy the whole note | ⇧⌘C |
| Clear the draft | ⇧⌘⌫ |
| Undo / redo | ⌘Z / ⇧⌘Z |
| Pin or unpin the window | ⌘P |
| Open Settings | ⌘, |
| Quit | ⌘Q |

## Using JotDown with VoiceOver

JotDown has no Dock icon. With VoiceOver on, press VO+M to reach the menu bar and choose the JotDown item, or use the popup shortcut above. Type your note and press ⌘S; you'll hear "Saved to …", or what went wrong.

The welcome guide can be opened again from the Help menu (shown while a JotDown window is open) or from More actions in the popup. Everything VoiceOver can do is listed under [Accessibility](#accessibility).

## Saving to Apple Notes

Notes are saved to a folder named **JotDown**. The first time you save, macOS asks you to let JotDown control Notes. If you declined, allow it in **System Settings → Privacy & Security → Automation**.

### Shortcuts setup (optional)

With the JotDown shortcut, notes are saved without Apple Notes opening in the background.

1. Open JotDown Settings (⌘,) and go to the **Saving** page.
2. Click **Add Shortcut**, then add it in the Shortcuts app without changing its name.
3. Verify the setup in JotDown.

If the shortcut fails, JotDown saves the note directly and tells you.

**Make it do anything:** once added, you can edit the shortcut to perform any action with your note text (use actions from Notion app to sent to notion, make API call etc.), which it receives as input. The only rule is to keep its name, **JotDown Send to Notes**, because that is how JotDown finds it.

**Known issue:** the monospaced font is not preserved when saving with the shortcut.

## Settings

<img src="Screenshots/settings.png" alt="JotDown settings window beside the editor window" width="100%" />

## Building from source

Open `JotDown.xcodeproj` in Xcode and run the `JotDown` scheme. Swift Package Manager fetches the dependencies:

- [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) for global hotkeys
- [Sparkle](https://github.com/sparkle-project/Sparkle) for app updates

## License

[Creative Commons Attribution-NonCommercial 4.0 International](LICENSE)

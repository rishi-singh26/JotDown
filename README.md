# JotDown

A menu bar app for macOS that saves quick notes to Apple Notes.

<img src="Screenshots/popup.png" alt="JotDown popup open below its menu bar icon" width="100%" />

## Features

- **Menu bar popup** for dashing off a thought.
- **Floating window** for longer notes, which you can pin above other windows.
- **Global hotkeys** for the popup and the window, which you can change in Settings.
- **Drafts are kept.** Your text stays in the editor until it is saved, even if saving fails.
- **Word count** as you type.
- **Editor settings** for text size, monospaced font and translucent backgrounds.
- **Launch at login** and automatic updates.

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
| Pin or unpin the window | ⌘P |
| Open Settings | ⌘, |
| Quit | ⌘Q |

## Using JotDown with VoiceOver

JotDown has no Dock icon. With VoiceOver on, press VO+M to reach the menu bar and choose the JotDown item, or use the popup shortcut above. VoiceOver moves to the note when the popup opens. ⌘S sends the note, and the result is spoken: "Saved to …", or what went wrong. Copying and clearing the draft are spoken too.

The welcome guide sets JotDown up in four steps and works with VoiceOver. Open it again from the Help menu (shown while a JotDown window is open) or from More actions in the popup.

## Saving to Apple Notes

Notes are saved to a folder named **JotDown**. The first time you save, macOS asks you to let JotDown control Notes. If you declined, allow it in **System Settings → Privacy & Security → Automation**.

### Shortcuts setup (optional)

With the JotDown shortcut, notes are saved without Apple Notes opening in the background.

1. Open JotDown Settings (⌘,) and go to the **Shortcuts** tab.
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

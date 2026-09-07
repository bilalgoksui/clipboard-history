# Clipboard History

Minimal macOS menubar clipboard history. Last 30 text and image items, stored only on this Mac.

No accounts, no cloud, no sync, no analytics, no network.

## Privacy

- History lives in `~/Library/Application Support/ClipboardHistory/`
- Nothing is uploaded
- Password-manager clipboard marks (`Concealed` / `Transient`) are ignored
- No Photos, Contacts, Camera, disk, or iCloud entitlements
- Paste into the frontmost app needs macOS Accessibility; that is used only to send ⌘V

## Requirements

macOS 14+ and Swift 6 (Xcode or Command Line Tools).

## Install

```sh
./scripts/build.sh --install
open "/Applications/Clipboard History.app"
```

Or download the `.zip` from [Releases](https://github.com/bilalgoksui/clipboard-history/releases), unzip, move the app to `/Applications`, then right-click → Open (unsigned ad-hoc build).

Login-at-startup works after the app is in `/Applications`. Turn it on from the menubar menu.

## Usage

- Menubar clipboard icon
- Hotkey: **⇧⌘V**
- Arrow keys + Enter to paste, Esc to close
- If Accessibility is denied, the item is still copied; paste with ⌘V

## Build a zip

```sh
./scripts/build.sh --package
```

Output: `dist/ClipboardHistory-macos.zip`

## License

MIT

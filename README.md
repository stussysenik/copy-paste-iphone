-[] easy fix we can automatically denote this by having an omnipresent button if apple can justify assistive touch then this is the assustive touch that you can also hise on the iphone screens

# CopyPaste

A minimal iOS clipboard history manager. CopyPaste silently captures everything you copy and organizes it into a searchable timeline — so you never lose a snippet again.

## Capture Methods

| Method | How it works | Trigger |
|--------|-------------|---------|
| **Foreground polling** | Reads `UIPasteboard` every 0.75 s while the app is open | Automatic |
| **Share Extension** | "Save to CopyPaste" in any app's share sheet | Manual — tap Share → Save to CopyPaste |
| **Home Screen Widget** | One-tap "Save" button on your home screen | Manual — tap the widget button |
| **Siri Shortcut** | "Save my clipboard in CopyPaste" | Voice — Hey Siri |

## The iOS Clipboard Limitation

Apple **intentionally restricts** clipboard access on iOS. Understanding these constraints explains why CopyPaste works the way it does:

### No background clipboard monitoring
iOS suspends apps within seconds of leaving the foreground. There is no API to continuously monitor the clipboard in the background. The 0.75-second foreground polling is the closest approximation.

### Widget extensions cannot read the clipboard
WidgetKit extensions run in a sandboxed process that does **not** have access to `UIPasteboard.general`. Any attempt to read it returns `nil`.

### The `openAppWhenRun` workaround
The home screen widget uses `Button(intent: SaveClipboardIntent())` where the intent declares `openAppWhenRun = true`. When tapped, iOS briefly launches the main app process (which **can** read the clipboard), saves the content, and returns. The app flashes on screen for a fraction of a second.

### iOS 16+ paste permission banner
Starting with iOS 16, the system shows a permission banner ("CopyPaste pasted from...") whenever an app reads the clipboard. This is by design and cannot be suppressed. The banner confirms the app is accessing your clipboard transparently.

## Architecture

| Layer | Technology |
|-------|-----------|
| UI | SwiftUI |
| Data | SwiftData |
| Language | Swift 6.0 (strict concurrency) |
| Shared storage | App Groups (`group.com.stussysenik.copypaste`) |
| Project generation | [XcodeGen](https://github.com/yonaskolb/XcodeGen) |

### Targets

- **CopyPaste** — Main app (foreground polling, timeline UI)
- **CopyPasteShare** — Share Extension (saves shared text/URLs)
- **CopyPasteWidget** — Home Screen Widget (one-tap save, clip count)

All three targets share `ClipboardEntry.swift` (SwiftData model) and `SharedContainer.swift` (App Group container factory) to read/write the same SQLite store.

## Build

Prerequisites: Xcode 15+, [XcodeGen](https://github.com/yonaskolb/XcodeGen), iOS 17+ device.

```bash
# Generate Xcode project from project.yml
xcodegen generate

# Open in Xcode
open CopyPaste.xcodeproj
```

Or with [FlowDeck](https://flowdeck.dev):

```bash
xcodegen generate
flowdeck project sync-profiles -w CopyPaste.xcodeproj -s CopyPaste -v
flowdeck run -w CopyPaste.xcodeproj -s CopyPaste -D senik --log
```

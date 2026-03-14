# CopyPaste — Progress

## What is CopyPaste?

A minimal iOS clipboard history manager. CopyPaste silently captures everything you copy and organizes it into a searchable timeline — so you never lose a snippet again.

## What You Can Do

- **4 capture methods** — foreground polling, Share Extension, home screen widget, Siri Shortcut
- **Pin, delete, copy** any entry from the timeline
- **Content type detection** — text, URLs, and images identified automatically
- **Search** across your entire clipboard history

## How It Works

| Layer | Technology |
|-------|-----------|
| UI | SwiftUI |
| Data | SwiftData (SQLite) |
| Language | Swift 6.0 (strict concurrency) |
| Shared storage | App Groups (`group.com.stussysenik.copypaste`) |
| Project generation | XcodeGen (`project.yml`) |

Three targets share the same data store through an App Group container:

- **CopyPaste** — main app (foreground polling at 0.75 s, timeline UI)
- **CopyPasteShare** — Share Extension (saves text/URLs from any app's share sheet)
- **CopyPasteWidget** — Home Screen Widget (one-tap save button, clip count display)

iOS does not allow background clipboard monitoring or widget-process clipboard reads. The widget works around this with `openAppWhenRun = true` — briefly launching the main app to read the clipboard, then returning.

## Version History

### v1.3 — Home Screen Widget, Share Extension & Siri Shortcut
- Added WidgetKit home screen widget with one-tap "Save Clipboard" button and live clip count
- Added Share Extension for saving text/URLs from any app's share sheet
- Added Siri Shortcut (`SaveClipboardIntent`) — "Save my clipboard in CopyPaste"
- Introduced App Group shared container (`group.com.stussysenik.copypaste`) so all 3 targets share one SwiftData store
- Moved from single-target to 3-target architecture (main app, widget, share extension)

### v1.1 — Background Refresh & Clear All
- Background app refresh for clipboard checks
- "Clear All" button to wipe history
- Code optimization and cleanup

### v1.0 — Initial Release
- Foreground clipboard polling (0.75 s interval)
- SwiftData-backed clipboard history timeline
- Pin, delete, copy actions on entries
- Content type detection (text, URL, image)

import AppIntents

/// Registers Siri Shortcuts phrases so the user can trigger clipboard saves
/// hands-free via voice commands.
///
/// ## How AppShortcutsProvider works
/// iOS discovers this type at install time and registers the phrases below.
/// When the user says one of these phrases, Siri runs the associated
/// `SaveClipboardIntent`, which opens the app briefly to read the clipboard.
///
/// Only compiled into the main app target — widget extensions don't need
/// to register shortcuts.
struct CopyPasteShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SaveClipboardIntent(),
            phrases: [
                "Save my clipboard in \(.applicationName)",
                "Clip it with \(.applicationName)"
            ],
            shortTitle: "Save Clipboard",
            systemImageName: "clipboard"
        )
    }
}

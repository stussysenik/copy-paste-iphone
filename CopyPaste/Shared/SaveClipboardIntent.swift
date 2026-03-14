import AppIntents
import SwiftData
import UIKit
import WidgetKit

/// App Intent that saves the current clipboard contents to the shared SwiftData store.
///
/// ## How it works
/// iOS widget extensions run in a separate process and **cannot** read
/// `UIPasteboard.general` directly. Setting `openAppWhenRun = true` causes
/// iOS to briefly launch the main app process, which **can** read the clipboard.
/// The intent then saves the content and returns a confirmation dialog.
///
/// This intent is compiled into both the main app and widget targets so it can
/// be used as a `Button(intent:)` in the widget and as a Siri Shortcut.
struct SaveClipboardIntent: AppIntent {

    /// Title shown in Shortcuts app and Siri suggestions.
    static let title: LocalizedStringResource = "Save Clipboard"

    /// Subtitle shown in Shortcuts app.
    static let description: IntentDescription = IntentDescription(
        "Saves the current clipboard contents to CopyPaste.",
        categoryName: "Clipboard"
    )

    /// Forces iOS to launch the main app process so we can read UIPasteboard.
    /// Without this, the widget process cannot access the system clipboard.
    static let openAppWhenRun: Bool = true

    /// Reads the clipboard, deduplicates against the most recent entry, and saves.
    ///
    /// ## Flow
    /// 1. Read `UIPasteboard.general.string`
    /// 2. Open the shared ModelContainer (App Group)
    /// 3. Check if the newest entry already has this content (dedup)
    /// 4. Insert a new `ClipboardEntry` if unique
    /// 5. Reload widget timelines so the count/snippets update
    /// 6. Return a spoken/displayed dialog result
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        // Step 1: Read clipboard
        guard let content = UIPasteboard.general.string,
              !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .result(dialog: "Nothing on the clipboard to save.")
        }

        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)

        // Step 2: Open shared store
        let container = try SharedContainer.makeSharedContainer()
        let context = ModelContext(container)

        // Step 3: Deduplicate against most recent entry
        var descriptor = FetchDescriptor<ClipboardEntry>(
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
        descriptor.fetchLimit = 1

        if let latest = try? context.fetch(descriptor).first,
           latest.content == trimmed {
            return .result(dialog: "Already saved — duplicate skipped.")
        }

        // Step 4: Save new entry
        let contentType = ClipboardContentType.detect(from: trimmed)
        let entry = ClipboardEntry(content: trimmed, contentType: contentType)
        context.insert(entry)
        try context.save()

        // Step 5: Refresh widget timelines
        WidgetCenter.shared.reloadAllTimelines()

        return .result(dialog: "Saved to CopyPaste!")
    }
}

import Foundation
import SwiftData
import UIKit
import Observation

// MARK: - ClipboardMonitor
/// The polling engine that bridges UIPasteboard and SwiftData.
///
/// ## Architecture: Observable Service
/// `@Observable` (iOS 17+) replaces `ObservableObject` + `@Published`.
/// SwiftUI automatically tracks which properties each view reads and only
/// re-renders when those specific properties change — fine-grained reactivity.
///
/// ## Why Polling? (iOS Constraint)
/// iOS does NOT provide a clipboard-changed notification or background clipboard access.
/// The only reliable approach is:
/// 1. Check `UIPasteboard.general.changeCount` (no privacy prompt — it's just an integer)
/// 2. Only read `.string` when changeCount differs (triggers iOS 16+ privacy banner once)
/// 3. Poll on a timer while the app is foregrounded
///
/// ## Privacy-Aware Design (System Directive #7)
/// - `changeCount` comparison is free — no system prompt
/// - `.string` access triggers the one-time iOS privacy banner
/// - We never read clipboard content unless changeCount proves it changed
/// - Data never leaves the device

@MainActor
@Observable
final class ClipboardMonitor {

    // MARK: - Properties

    /// The SwiftData context for persisting clipboard entries.
    private var modelContext: ModelContext

    /// Tracks the last-seen UIPasteboard changeCount to detect new copies.
    /// Reading changeCount does NOT trigger the iOS privacy banner.
    /// Initialized to -1 so the first `checkClipboard()` always reads — this ensures
    /// content copied before the app launches is captured on first foreground.
    private var lastChangeCount: Int = -1

    /// The content string from the most recently stored entry.
    /// Used for consecutive deduplication — if the user copies "hello" twice
    /// in a row, we only store it once.
    private var lastStoredContent: String?

    /// The active polling timer. Nil when app is backgrounded.
    private var timer: Timer?

    /// Controls the "Copied" toast visibility in ContentView.
    var showCopyToast: Bool = false

    /// The text that was just copied (for toast display).
    var lastCopiedText: String = ""

    // MARK: - Init

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        loadLastStoredContent()
    }

    // MARK: - Polling Control

    /// Begins clipboard polling at 1.5-second intervals.
    ///
    /// Called when `scenePhase` transitions to `.active`.
    /// The 1.5s interval balances responsiveness with battery impact.
    /// Each poll is <0.1ms when changeCount hasn't changed (just an int comparison).
    func startPolling() {
        // Avoid duplicate timers
        stopPolling()

        // Immediate check on foreground — captures anything copied while backgrounded
        checkClipboard()

        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkClipboard()
            }
        }
    }

    /// Stops polling. Called when `scenePhase` leaves `.active`.
    func stopPolling() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Clipboard Operations

    /// Compares changeCount, reads content if changed, deduplicates, and persists.
    ///
    /// ## Flow
    /// ```
    /// changeCount same? → return (no privacy prompt, no work)
    /// changeCount different? → read .string → deduplicate → save ClipboardEntry
    /// ```
    func checkClipboard() {
        let pasteboard = UIPasteboard.general
        let currentChangeCount = pasteboard.changeCount

        // changeCount unchanged → nothing new copied
        guard currentChangeCount != lastChangeCount else { return }
        lastChangeCount = currentChangeCount

        // Read clipboard content — this triggers the iOS 16+ privacy banner on first access
        guard let content = pasteboard.string, !content.isEmpty else { return }

        // Consecutive dedup: skip if identical to the last stored entry
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != lastStoredContent else { return }

        // Create and persist the new entry
        let contentType = ClipboardContentType.detect(from: trimmed)
        let entry = ClipboardEntry(content: trimmed, contentType: contentType)
        modelContext.insert(entry)

        // Explicit save for crash safety (System Directive #2)
        try? modelContext.save()

        lastStoredContent = trimmed
    }

    /// Writes content to the system clipboard and prevents re-detection.
    ///
    /// After writing, we update `lastChangeCount` and `lastStoredContent`
    /// so the next polling cycle doesn't re-capture what the user just copied
    /// from within our own app.
    ///
    /// - Parameter content: The text to place on the clipboard.
    func copyToClipboard(_ content: String) {
        let pasteboard = UIPasteboard.general
        pasteboard.string = content

        // Prevent re-detection loop
        lastChangeCount = pasteboard.changeCount
        lastStoredContent = content.trimmingCharacters(in: .whitespacesAndNewlines)

        // Trigger toast
        lastCopiedText = content
        showCopyToast = true

        // Auto-dismiss toast after 1.5 seconds
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            showCopyToast = false
        }
    }

    // MARK: - Private Helpers

    /// Loads the most recent entry's content for dedup initialization.
    /// Called once at init to survive app restarts.
    private func loadLastStoredContent() {
        var descriptor = FetchDescriptor<ClipboardEntry>(
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
        descriptor.fetchLimit = 1

        if let latest = try? modelContext.fetch(descriptor).first {
            lastStoredContent = latest.content
        }
    }
}

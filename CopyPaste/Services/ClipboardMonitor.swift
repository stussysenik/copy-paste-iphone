import Foundation
import SwiftData
import UIKit
import Observation
import WidgetKit

/// Polls UIPasteboard and persists new clipboard content via SwiftData.
@MainActor
@Observable
final class ClipboardMonitor {

    private var modelContext: ModelContext

    /// Last-seen UIPasteboard changeCount. Initialized to -1 to capture pre-launch content.
    private var lastChangeCount: Int = -1

    /// Most recent stored content string for consecutive deduplication.
    private var lastStoredContent: String?

    private var timer: Timer?

    /// Controls the "Copied" toast visibility in ContentView.
    var showCopyToast: Bool = false

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        loadLastStoredContent()
    }

    // MARK: - Polling

    /// Starts clipboard polling at 0.75-second intervals. Called on `.active` scene phase.
    func startPolling() {
        stopPolling()
        checkClipboard()

        timer = Timer.scheduledTimer(withTimeInterval: 0.75, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkClipboard()
            }
        }
    }

    /// Stops polling. Called when scene phase leaves `.active`.
    func stopPolling() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Clipboard Check

    /// Reads clipboard if changeCount changed, deduplicates, and persists.
    func checkClipboard() {
        let pasteboard = UIPasteboard.general
        let currentChangeCount = pasteboard.changeCount

        guard currentChangeCount != lastChangeCount else { return }
        lastChangeCount = currentChangeCount

        guard let content = pasteboard.string, !content.isEmpty else { return }

        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != lastStoredContent else { return }

        let contentType = ClipboardContentType.detect(from: trimmed)
        let entry = ClipboardEntry(content: trimmed, contentType: contentType)
        modelContext.insert(entry)
        try? modelContext.save()

        lastStoredContent = trimmed

        // Keep widget in sync when user is in the app
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Best-effort background clipboard check. Called from BGAppRefreshTask.
    /// On iOS 16+ clipboard reads in background typically return nil, but costs nothing to try.
    func backgroundCheck() {
        checkClipboard()
    }

    // MARK: - Copy Out

    /// Writes content to system clipboard and prevents re-detection.
    func copyToClipboard(_ content: String) {
        let pasteboard = UIPasteboard.general
        pasteboard.string = content

        lastChangeCount = pasteboard.changeCount
        lastStoredContent = content.trimmingCharacters(in: .whitespacesAndNewlines)

        showCopyToast = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            showCopyToast = false
        }
    }

    // MARK: - Private

    /// Loads the most recent entry's content for dedup across app restarts.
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

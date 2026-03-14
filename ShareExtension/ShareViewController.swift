import UIKit
import SwiftData
import UniformTypeIdentifiers

/// Share Extension entry point.
///
/// When a user taps Share → "Save to CopyPaste" in any app, iOS loads this
/// controller. It extracts the shared text, writes it into the SwiftData store
/// that lives in the App Group container (the same store the main app reads),
/// then dismisses itself. The whole flow takes < 1 second.
///
/// ## How iOS Share Extensions work
/// - The system creates an `NSExtensionContext` containing `NSExtensionItem`s.
/// - Each item has `attachments` — `NSItemProvider`s typed by UTType.
/// - We look for `.plainText`, load it, save it, and complete the request.
/// - Share Extensions run in a separate process from the main app.
///   They share data with the main app through an App Group container.
final class ShareViewController: UIViewController {

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        handleSharedContent()
    }

    // MARK: - Shared Content Handling

    /// Extracts text from the extension context and saves it to the shared store.
    ///
    /// ## Flow
    /// 1. Pull `NSExtensionItem`s from `extensionContext`
    /// 2. Find the first `NSItemProvider` that conforms to `.plainText`
    /// 3. Load the string asynchronously
    /// 4. Open the shared ModelContainer (App Group path)
    /// 5. Insert a new `ClipboardEntry`
    /// 6. Dismiss the extension
    private func handleSharedContent() {
        guard let items = extensionContext?.inputItems as? [NSExtensionItem] else {
            completeRequest()
            return
        }

        // Find the first text attachment across all input items
        for item in items {
            guard let attachments = item.attachments else { continue }

            for provider in attachments {
                if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) { data, _ in
                        guard let text = data as? String, !text.isEmpty else {
                            Task { @MainActor [weak self] in self?.completeRequest() }
                            return
                        }
                        Task { @MainActor [weak self] in self?.saveEntry(text) }
                    }
                    return // Only process the first text attachment
                }

                // Also handle URLs shared as URLs (e.g. Safari share button)
                if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                    provider.loadItem(forTypeIdentifier: UTType.url.identifier) { data, _ in
                        let urlString: String?
                        if let url = data as? URL {
                            urlString = url.absoluteString
                        } else if let str = data as? String {
                            urlString = str
                        } else {
                            urlString = nil
                        }

                        guard let text = urlString, !text.isEmpty else {
                            Task { @MainActor [weak self] in self?.completeRequest() }
                            return
                        }
                        Task { @MainActor [weak self] in self?.saveEntry(text) }
                    }
                    return
                }
            }
        }

        // No supported content found
        completeRequest()
    }

    /// Creates a `ClipboardEntry` in the shared SwiftData store.
    ///
    /// Uses `SharedContainer` to access the same App Group store that the
    /// main app and widget extension read/write.
    private func saveEntry(_ text: String) {
        do {
            let container = try SharedContainer.makeSharedContainer()
            let context = ModelContext(container)

            let contentType = ClipboardContentType.detect(from: text)
            let entry = ClipboardEntry(content: text, contentType: contentType)
            context.insert(entry)
            try context.save()
        } catch {
            // Best-effort — if save fails, we still dismiss gracefully.
            print("ShareExtension: failed to save entry — \(error)")
        }

        completeRequest()
    }

    /// Tells iOS we're done — dismisses the share sheet.
    private func completeRequest() {
        DispatchQueue.main.async {
            self.extensionContext?.completeRequest(returningItems: nil)
        }
    }
}

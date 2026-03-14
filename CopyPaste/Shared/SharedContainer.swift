import Foundation
import SwiftData

/// Single source of truth for the App Group container used by all three targets
/// (main app, Share Extension, Widget Extension).
///
/// ## Why an App Group?
/// Each iOS process (app, extension) has its own sandbox. To share a SwiftData
/// store between them, we place the SQLite file inside a shared App Group
/// container that all targets can read/write.
enum SharedContainer {

    /// App Group identifier — must match the value in every target's entitlements.
    static let appGroupID = "group.com.stussysenik.copypaste"

    /// SwiftData store filename inside the App Group container.
    static let storeName = "CopyPaste.store"

    /// Builds a `ModelContainer` that lives in the App Group shared directory.
    ///
    /// Both the main app, Share Extension, and Widget Extension call this so
    /// they all read/write the same SQLite file. Without this, each process
    /// would create its own private store and entries wouldn't sync.
    static func makeSharedContainer() throws -> ModelContainer {
        guard let appGroupURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupID
        ) else {
            fatalError("App Group '\(appGroupID)' not configured — check entitlements.")
        }

        let storeURL = appGroupURL.appendingPathComponent(storeName)
        let config = ModelConfiguration(url: storeURL)
        return try ModelContainer(for: ClipboardEntry.self, configurations: config)
    }
}

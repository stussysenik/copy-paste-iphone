import Foundation
import SwiftData

// MARK: - ClipboardEntry
/// The core data model for a clipboard history item.
///
/// ## Architecture Pattern: SwiftData @Model
/// SwiftData (iOS 17+) replaces Core Data with a declarative, Swift-native persistence layer.
/// Annotating a class with `@Model` automatically:
/// - Generates a schema from stored properties
/// - Tracks mutations for automatic saves
/// - Makes the class observable (like @Observable)
///
/// ## Crash Persistence
/// SwiftData autosaves on context changes. Combined with explicit `modelContext.save()` calls
/// in ClipboardMonitor, entries survive force-quit, crash, and restart — the #2 system directive.

@Model
final class ClipboardEntry {

    // MARK: Stored Properties

    /// Stable identity for diffing and SwiftUI list management.
    var id: UUID

    /// The raw clipboard text. Stored verbatim — no sanitization, no truncation.
    var content: String

    /// Detected content category stored as a raw string for migration safety.
    /// Using String instead of an enum avoids SwiftData schema migration issues
    /// when adding new content types in future versions.
    var contentType: String

    /// Capture timestamp. Used for sectioning (Today/Yesterday/etc.) and relative formatting.
    var timestamp: Date

    /// User-pinned entries float to the top in a dedicated section.
    var isPinned: Bool

    // MARK: Init

    init(
        content: String,
        contentType: ClipboardContentType = .text,
        timestamp: Date = .now,
        isPinned: Bool = false
    ) {
        self.id = UUID()
        self.content = content
        self.contentType = contentType.rawValue
        self.timestamp = timestamp
        self.isPinned = isPinned
    }

    // MARK: Computed

    /// Type-safe accessor for the stored `contentType` string.
    var detectedType: ClipboardContentType {
        ClipboardContentType(rawValue: contentType) ?? .text
    }
}

// MARK: - ClipboardContentType
/// Classifies clipboard content for iconography and potential future actions.
///
/// ## Design Note
/// Detection uses simple heuristics (prefix checks, regex) rather than NLP.
/// This keeps the check <1ms — critical since it runs on every clipboard capture.

enum ClipboardContentType: String, CaseIterable, Sendable {
    case url
    case email
    case phone
    case number
    case text

    /// Factory method: inspects the string and returns the best-fit content type.
    ///
    /// Detection order matters — a URL containing digits shouldn't match as `.number`.
    /// We check most-specific patterns first (URL → email → phone → number → text).
    static func detect(from content: String) -> ClipboardContentType {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)

        // URL: starts with http(s):// or www., or is a valid URL
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") || trimmed.hasPrefix("www.") {
            return .url
        }
        if let url = URL(string: trimmed), url.scheme != nil, url.host != nil {
            return .url
        }

        // Email: simple pattern check — contains @ with text on both sides and a dot after @
        if trimmed.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil {
            return .email
        }

        // Phone: digits, spaces, dashes, parens, plus sign — at least 7 digit characters
        let digitsOnly = trimmed.filter(\.isNumber)
        if digitsOnly.count >= 7 && digitsOnly.count <= 15 {
            let phoneChars = CharacterSet(charactersIn: "0123456789+()-. ")
            if trimmed.unicodeScalars.allSatisfy({ phoneChars.contains($0) }) {
                return .phone
            }
        }

        // Number: pure numeric content (with optional decimal/comma formatting)
        if trimmed.range(of: #"^-?[\d,]+\.?\d*$"#, options: .regularExpression) != nil {
            return .number
        }

        return .text
    }

    /// SF Symbol name for display in ClipboardEntryCard.
    var iconName: String {
        switch self {
        case .url: "link"
        case .email: "envelope"
        case .phone: "phone"
        case .number: "number"
        case .text: "doc.plaintext"
        }
    }
}

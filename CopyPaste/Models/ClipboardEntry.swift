import Foundation
import SwiftData

/// Core data model for a clipboard history item, persisted via SwiftData.
@Model
final class ClipboardEntry {

    var id: UUID
    var content: String
    /// Stored as raw string for SwiftData schema migration safety.
    var contentType: String
    var timestamp: Date
    var isPinned: Bool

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

    /// Type-safe accessor for the stored contentType string.
    var detectedType: ClipboardContentType {
        ClipboardContentType(rawValue: contentType) ?? .text
    }
}

/// Classifies clipboard content for iconography.
enum ClipboardContentType: String, CaseIterable, Sendable {
    case url, email, phone, number, text

    /// Detects content type using fast heuristics (prefix checks, regex).
    static func detect(from content: String) -> ClipboardContentType {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") || trimmed.hasPrefix("www.") {
            return .url
        }
        if let url = URL(string: trimmed), url.scheme != nil, url.host != nil {
            return .url
        }
        if trimmed.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil {
            return .email
        }

        let digitsOnly = trimmed.filter(\.isNumber)
        if digitsOnly.count >= 7 && digitsOnly.count <= 15 {
            let phoneChars = CharacterSet(charactersIn: "0123456789+()-. ")
            if trimmed.unicodeScalars.allSatisfy({ phoneChars.contains($0) }) {
                return .phone
            }
        }

        if trimmed.range(of: #"^-?[\d,]+\.?\d*$"#, options: .regularExpression) != nil {
            return .number
        }

        return .text
    }

    /// SF Symbol name for display.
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

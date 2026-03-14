import SwiftUI
import SwiftData

// MARK: - ClipboardEntryCard
/// A single clipboard history row: DateBadge + content preview + gestures.
///
/// ## Interaction Design (System Directive #3)
/// Tap-to-copy must feel instant (<100ms perceived). We achieve this by:
/// 1. Writing to pasteboard synchronously (UIPasteboard is main-thread, ~0.1ms)
/// 2. Firing `.sensoryFeedback(.success)` simultaneously
/// 3. Showing a PhaseAnimator scale+opacity bounce that confirms the action visually
///
/// The animation is cosmetic confirmation — the copy is already done before
/// the first animation frame renders.
///
/// ## Swipe Actions
/// - **Trailing (destructive):** Delete — red, removes entry from SwiftData
/// - **Leading:** Pin/Unpin — orange accent, toggles `isPinned`

struct ClipboardEntryCard: View {

    let entry: ClipboardEntry
    let onCopy: (String) -> Void

    @Environment(\.modelContext) private var modelContext

    /// Drives the PhaseAnimator bounce on tap.
    @State private var isCopied = false

    var body: some View {
        Button {
            copyEntry()
        } label: {
            cardContent
        }
        .buttonStyle(.plain)
        .scaleEffect(isCopied ? 0.97 : 1.0)
        .opacity(isCopied ? 0.7 : 1.0)
        .animation(.spring(duration: 0.3, bounce: 0.4), value: isCopied)
        .sensoryFeedback(.success, trigger: isCopied)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                deleteEntry()
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                togglePin()
            } label: {
                Label(
                    entry.isPinned ? "Unpin" : "Pin",
                    systemImage: entry.isPinned ? "pin.slash" : "pin"
                )
            }
            .tint(.orange)
        }
        .accessibilityLabel(accessibilityDescription)
        .accessibilityHint("Double tap to copy to clipboard")
    }

    // MARK: - Card Content

    private var cardContent: some View {
        HStack(alignment: .top, spacing: 12) {
            DateBadge(date: entry.timestamp)

            VStack(alignment: .leading, spacing: 4) {
                // Content preview — 3-line truncation keeps cards compact
                Text(entry.content)
                    .font(.body)
                    .lineLimit(3)
                    .foregroundStyle(.primary)

                HStack(spacing: 6) {
                    // Relative timestamp
                    Text(RelativeTimeFormatter.string(for: entry.timestamp))
                        .font(.caption)
                        .foregroundStyle(.tertiary)

                    // Content type icon (only for non-text types)
                    if entry.detectedType != .text {
                        Image(systemName: entry.detectedType.iconName)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }

                    // Pin indicator
                    if entry.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle()) // Expand tap target to full row
    }

    // MARK: - Actions

    /// Copies content to clipboard and triggers visual feedback.
    ///
    /// The feedback sequence: write pasteboard → fire haptic → animate bounce.
    /// All three happen in the same run loop tick for perceived instantaneity.
    private func copyEntry() {
        onCopy(entry.content)

        // Trigger bounce animation
        isCopied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            isCopied = false
        }
    }

    /// Removes the entry from SwiftData. Autosave persists the deletion.
    private func deleteEntry() {
        modelContext.delete(entry)
    }

    /// Toggles the pinned state. Pinned entries appear in their own section.
    private func togglePin() {
        entry.isPinned.toggle()
    }

    // MARK: - Accessibility

    private var accessibilityDescription: String {
        let pinStatus = entry.isPinned ? "Pinned. " : ""
        let typeDesc = entry.detectedType != .text ? "\(entry.detectedType.rawValue). " : ""
        let time = RelativeTimeFormatter.string(for: entry.timestamp)
        return "\(pinStatus)\(typeDesc)\(entry.content). \(time)"
    }
}

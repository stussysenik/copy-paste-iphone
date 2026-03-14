import SwiftUI
import SwiftData

/// A clipboard history row: DateBadge + content preview + tap-to-copy + swipe actions.
struct ClipboardEntryCard: View {

    let entry: ClipboardEntry
    let onCopy: (String) -> Void

    @Environment(\.modelContext) private var modelContext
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

    private var cardContent: some View {
        HStack(alignment: .top, spacing: 12) {
            DateBadge(date: entry.timestamp)

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.content)
                    .font(.body)
                    .lineLimit(3)
                    .foregroundStyle(.primary)

                HStack(spacing: 6) {
                    Text(RelativeTimeFormatter.string(for: entry.timestamp))
                        .font(.caption)
                        .foregroundStyle(.tertiary)

                    if entry.detectedType != .text {
                        Image(systemName: entry.detectedType.iconName)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }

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
        .contentShape(Rectangle())
    }

    // MARK: - Actions

    private func copyEntry() {
        onCopy(entry.content)
        isCopied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            isCopied = false
        }
    }

    private func deleteEntry() {
        modelContext.delete(entry)
    }

    private func togglePin() {
        entry.isPinned.toggle()
    }

    private var accessibilityDescription: String {
        let pinStatus = entry.isPinned ? "Pinned. " : ""
        let typeDesc = entry.detectedType != .text ? "\(entry.detectedType.rawValue). " : ""
        let time = RelativeTimeFormatter.string(for: entry.timestamp)
        return "\(pinStatus)\(typeDesc)\(entry.content). \(time)"
    }
}

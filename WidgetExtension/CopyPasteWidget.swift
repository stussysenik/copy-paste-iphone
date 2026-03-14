import WidgetKit
import SwiftUI
import SwiftData
import AppIntents

// MARK: - Timeline Provider

/// Provides timeline entries for the CopyPaste widget.
///
/// ## How WidgetKit Timelines work
/// WidgetKit calls `getTimeline(in:completion:)` to get a set of entries,
/// each with a date. The system renders the widget for each entry at its date.
/// We use `.never` policy — the timeline only refreshes when explicitly
/// requested via `WidgetCenter.shared.reloadAllTimelines()`.
struct CopyPasteTimelineProvider: TimelineProvider {

    /// Placeholder shown while the widget loads for the first time.
    func placeholder(in context: Context) -> CopyPasteTimelineEntry {
        CopyPasteTimelineEntry(date: .now, clipCount: 0, recentSnippets: [])
    }

    /// Snapshot shown in the widget gallery (Add Widget screen).
    func getSnapshot(in context: Context, completion: @escaping (CopyPasteTimelineEntry) -> Void) {
        let entry = fetchEntry()
        completion(entry)
    }

    /// Timeline used for actual widget display.
    func getTimeline(in context: Context, completion: @escaping (Timeline<CopyPasteTimelineEntry>) -> Void) {
        let entry = fetchEntry()
        // `.never` — we manually reload from SaveClipboardIntent and ClipboardMonitor
        let timeline = Timeline(entries: [entry], policy: .never)
        completion(timeline)
    }

    /// Reads from the shared SwiftData store to build a timeline entry.
    private func fetchEntry() -> CopyPasteTimelineEntry {
        do {
            let container = try SharedContainer.makeSharedContainer()
            let context = ModelContext(container)

            // Total clip count
            let countDescriptor = FetchDescriptor<ClipboardEntry>()
            let totalCount = (try? context.fetchCount(countDescriptor)) ?? 0

            // 5 most recent snippets for the medium widget
            var recentDescriptor = FetchDescriptor<ClipboardEntry>(
                sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
            )
            recentDescriptor.fetchLimit = 5

            let recentEntries = (try? context.fetch(recentDescriptor)) ?? []
            let snippets = recentEntries.map { entry in
                String(entry.content.prefix(50))
            }

            return CopyPasteTimelineEntry(
                date: .now,
                clipCount: totalCount,
                recentSnippets: snippets
            )
        } catch {
            return CopyPasteTimelineEntry(date: .now, clipCount: 0, recentSnippets: [])
        }
    }
}

// MARK: - Timeline Entry

/// Data snapshot the widget renders from.
struct CopyPasteTimelineEntry: TimelineEntry {
    let date: Date
    let clipCount: Int
    let recentSnippets: [String]
}

// MARK: - Widget Views

/// Small widget: clip count + "Save" button.
struct CopyPasteWidgetSmallView: View {
    let entry: CopyPasteTimelineEntry

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "clipboard")
                    .font(.title2)
                    .foregroundStyle(.tint)
                Spacer()
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("\(entry.clipCount)")
                    .font(.system(.title, design: .rounded, weight: .bold))
                Text(entry.clipCount == 1 ? "clip saved" : "clips saved")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(intent: SaveClipboardIntent()) {
                Label("Save", systemImage: "plus.circle.fill")
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.small)
        }
        .padding()
    }
}

/// Medium widget: clip count + "Save" button + 5 recent clip snippets.
struct CopyPasteWidgetMediumView: View {
    let entry: CopyPasteTimelineEntry

    var body: some View {
        HStack(spacing: 16) {
            // Left column: count + save button
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Image(systemName: "clipboard")
                        .font(.title2)
                        .foregroundStyle(.tint)
                    Text("\(entry.clipCount)")
                        .font(.system(.title, design: .rounded, weight: .bold))
                    Text(entry.clipCount == 1 ? "clip" : "clips")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button(intent: SaveClipboardIntent()) {
                    Label("Save", systemImage: "plus.circle.fill")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
            }
            .frame(width: 100)

            // Right column: recent snippets
            VStack(alignment: .leading, spacing: 4) {
                if entry.recentSnippets.isEmpty {
                    Text("No clips yet")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxHeight: .infinity)
                } else {
                    ForEach(Array(entry.recentSnippets.enumerated()), id: \.offset) { _, snippet in
                        Text(snippet)
                            .font(.caption2)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
    }
}

// MARK: - Widget Configuration

/// The CopyPaste home screen widget.
///
/// Supports small and medium sizes. The small widget shows the clip count
/// and a save button. The medium widget adds recent clip snippets.
struct CopyPasteWidget: Widget {
    let kind: String = "CopyPasteWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CopyPasteTimelineProvider()) { entry in
            if #available(iOSApplicationExtension 17.0, *) {
                CopyPasteWidgetEntryView(entry: entry)
                    .containerBackground(.fill.tertiary, for: .widget)
            } else {
                CopyPasteWidgetEntryView(entry: entry)
            }
        }
        .configurationDisplayName("CopyPaste")
        .description("Quick-save your clipboard and see recent clips.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Routes to the correct view based on widget family size.
struct CopyPasteWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: CopyPasteTimelineEntry

    var body: some View {
        switch family {
        case .systemMedium:
            CopyPasteWidgetMediumView(entry: entry)
        default:
            CopyPasteWidgetSmallView(entry: entry)
        }
    }
}

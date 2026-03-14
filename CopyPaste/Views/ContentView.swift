import SwiftUI
import SwiftData

// MARK: - ViewMode
/// Toggle between two timeline presentations for clipboard history.
///
/// ## Why Two Modes?
/// **List** mode optimizes for recency — "what did I just copy?" — with
/// granular sections (Today, Yesterday, This Week) for recent entries
/// that gracefully degrade to weekly then monthly grouping for older ones.
///
/// **Weeks** mode optimizes for temporal browsing — "what did I copy last week?"
/// — with uniform ISO week sections that make it easy to scan by week boundaries.
///
/// Both modes show the same data in a flat scrollable list. The only difference
/// is section grouping logic. This keeps the UI simple (System Directive #1).

enum ViewMode: String, CaseIterable {
    case list = "List"
    case weeks = "Weeks"
}

// MARK: - TimelineSection
/// A group of clipboard entries under a shared temporal header.
///
/// ## Why a Struct Instead of an Enum?
/// The original `DateGroup` enum had fixed cases (Today, Yesterday, etc.).
/// Hypertime introduces dynamic sections like "Week 10 · Mar 3–9" and
/// "February 2026" whose titles depend on the data. A struct with an `id`
/// and `title` handles both fixed and dynamic sections cleanly.
///
/// ## SwiftUI Integration
/// Conforms to `Identifiable` for use in `ForEach`. The `id` is a stable
/// string key (e.g., "week-2026-W10") that survives re-renders — this
/// lets SwiftUI animate section additions/removals correctly.

struct TimelineSection: Identifiable {
    let id: String
    let title: String
    let entries: [ClipboardEntry]
}

// MARK: - ContentView
/// The single screen of the app: a sectioned timeline of clipboard entries.
///
/// ## Architecture: @Query + Computed Sections
/// SwiftData's `@Query` macro auto-fetches and observes the model store.
/// When ClipboardMonitor inserts a new entry, `@Query` triggers a re-render
/// automatically — no manual refreshing, no NotificationCenter, no Combine.
///
/// The `sections` computed property transforms the flat `entries` array into
/// ordered `TimelineSection` groups based on the current `ViewMode`.
///
/// ## Sections — Hypertime Grouping
/// **List mode**: Pinned → Today → Yesterday → This Week → [recent weeks] → [older months]
/// **Weeks mode**: Pinned → [ISO week sections, newest first]
///
/// ## Toast Pattern
/// The "Copied" toast uses `.overlay` + `.transition(.move)` rather than
/// a custom notification framework. Simple, zero dependencies, native feel.

struct ContentView: View {

    @Query(sort: \ClipboardEntry.timestamp, order: .reverse)
    private var entries: [ClipboardEntry]

    @Environment(\.modelContext) private var modelContext

    /// The shared clipboard monitor, passed from the App struct.
    var monitor: ClipboardMonitor

    /// Current timeline grouping mode: List (temporal hierarchy) or Weeks (ISO weeks).
    @State private var viewMode: ViewMode = .list

    var body: some View {
        NavigationStack {
            ZStack {
                if entries.isEmpty {
                    EmptyStateView()
                } else {
                    entryList
                }
            }
            .navigationTitle("CopyPaste")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    viewModePicker
                }
            }
            .overlay(alignment: .bottom) {
                toastOverlay
            }
        }
    }

    // MARK: - View Mode Picker

    /// Segmented control for switching between List and Weeks view modes.
    ///
    /// ## SwiftUI Pattern: Picker with .segmented Style
    /// A `Picker` with `.pickerStyle(.segmented)` renders as a `UISegmentedControl`.
    /// Placed in the toolbar's `.topBarTrailing` slot, it sits compactly
    /// next to the navigation title without taking full width.
    private var viewModePicker: some View {
        Picker("View", selection: $viewMode) {
            ForEach(ViewMode.allCases, id: \.self) { mode in
                Text(mode.rawValue).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .frame(width: 140)
    }

    // MARK: - Entry List

    private var entryList: some View {
        List {
            ForEach(sections) { section in
                Section {
                    ForEach(section.entries) { entry in
                        ClipboardEntryCard(entry: entry) { content in
                            monitor.copyToClipboard(content)
                        }
                    }
                } header: {
                    Text(section.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(nil)
                }
            }
        }
        .listStyle(.plain)
        .animation(.spring(duration: 0.35), value: entries.count)
    }

    // MARK: - Toast Overlay

    @ViewBuilder
    private var toastOverlay: some View {
        if monitor.showCopyToast {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("Copied")
                    .font(.subheadline.weight(.medium))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
            .padding(.bottom, 20)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .animation(.spring(duration: 0.4, bounce: 0.3), value: monitor.showCopyToast)
        }
    }

    // MARK: - Section Computation

    /// Routes to the appropriate grouping algorithm based on view mode.
    private var sections: [TimelineSection] {
        switch viewMode {
        case .list: return listModeSections
        case .weeks: return weeksModeSections
        }
    }

    // MARK: - List Mode Sections

    /// Groups entries into a temporal hierarchy optimized for recency.
    ///
    /// ## Grouping Strategy
    /// 1. **Pinned** — always first, regardless of timestamp
    /// 2. **Today** — entries from the current calendar day
    /// 3. **Yesterday** — entries from the previous calendar day
    /// 4. **This Week** — remaining entries from the current calendar week
    /// 5. **Past weeks** — entries from the past 4 weeks, grouped by ISO week
    /// 6. **Past months** — entries older than 4 weeks, grouped by calendar month
    ///
    /// This creates a "funnel" effect: fine-grained sections for recent items
    /// (where recency matters most) that progressively coarsen for older items
    /// (where exact timing matters less).
    private var listModeSections: [TimelineSection] {
        let calendar = Calendar.current
        let now = Date.now
        guard let fourWeeksAgo = calendar.date(byAdding: .weekOfYear, value: -4, to: now) else {
            return []
        }

        var pinned: [ClipboardEntry] = []
        var today: [ClipboardEntry] = []
        var yesterday: [ClipboardEntry] = []
        var thisWeek: [ClipboardEntry] = []
        var recentWeeks: [String: [ClipboardEntry]] = [:]
        var olderMonths: [String: [ClipboardEntry]] = [:]

        for entry in entries {
            if entry.isPinned {
                pinned.append(entry)
            } else if calendar.isDateInToday(entry.timestamp) {
                today.append(entry)
            } else if calendar.isDateInYesterday(entry.timestamp) {
                yesterday.append(entry)
            } else if isInCurrentWeek(entry.timestamp, calendar: calendar, now: now) {
                thisWeek.append(entry)
            } else if entry.timestamp >= fourWeeksAgo {
                let key = weekKey(for: entry.timestamp, calendar: calendar)
                recentWeeks[key, default: []].append(entry)
            } else {
                let key = monthKey(for: entry.timestamp, calendar: calendar)
                olderMonths[key, default: []].append(entry)
            }
        }

        // Build ordered sections array
        var result: [TimelineSection] = []

        if !pinned.isEmpty {
            result.append(TimelineSection(id: "pinned", title: "Pinned", entries: pinned))
        }
        if !today.isEmpty {
            result.append(TimelineSection(id: "today", title: "Today", entries: today))
        }
        if !yesterday.isEmpty {
            result.append(TimelineSection(id: "yesterday", title: "Yesterday", entries: yesterday))
        }
        if !thisWeek.isEmpty {
            result.append(TimelineSection(id: "thisWeek", title: "This Week", entries: thisWeek))
        }

        // Past week sections — sorted by key descending (most recent week first)
        for key in recentWeeks.keys.sorted(by: >) {
            guard let weekEntries = recentWeeks[key], let first = weekEntries.first else { continue }
            let title = RelativeTimeFormatter.weekRangeString(for: first.timestamp)
            result.append(TimelineSection(id: "week-\(key)", title: title, entries: weekEntries))
        }

        // Past month sections — sorted by key descending (most recent month first)
        for key in olderMonths.keys.sorted(by: >) {
            guard let monthEntries = olderMonths[key], let first = monthEntries.first else { continue }
            let title = RelativeTimeFormatter.monthYearString(for: first.timestamp)
            result.append(TimelineSection(id: "month-\(key)", title: title, entries: monthEntries))
        }

        return result
    }

    // MARK: - Weeks Mode Sections

    /// Groups ALL entries by ISO week for uniform weekly browsing.
    ///
    /// Unlike List mode (which uses Today/Yesterday/This Week for recent entries),
    /// Weeks mode always shows full ISO week sections. This makes it easy to
    /// answer "what did I copy during week 10?" without context-dependent labels.
    ///
    /// Pinned entries still float to the top in their own section.
    private var weeksModeSections: [TimelineSection] {
        let calendar = Calendar.current

        var pinned: [ClipboardEntry] = []
        var weekBuckets: [String: [ClipboardEntry]] = [:]

        for entry in entries {
            if entry.isPinned {
                pinned.append(entry)
            } else {
                let key = weekKey(for: entry.timestamp, calendar: calendar)
                weekBuckets[key, default: []].append(entry)
            }
        }

        var result: [TimelineSection] = []

        if !pinned.isEmpty {
            result.append(TimelineSection(id: "pinned", title: "Pinned", entries: pinned))
        }

        // Week sections — sorted by key descending (most recent week first)
        for key in weekBuckets.keys.sorted(by: >) {
            guard let weekEntries = weekBuckets[key], let first = weekEntries.first else { continue }
            let title = RelativeTimeFormatter.weekRangeString(for: first.timestamp)
            result.append(TimelineSection(id: "week-\(key)", title: title, entries: weekEntries))
        }

        return result
    }

    // MARK: - Date Helpers

    /// Checks if a date falls within the current calendar week.
    ///
    /// Uses `yearForWeekOfYear` (not just `year`) to correctly handle
    /// week 1 of January that may include days from the previous December.
    private func isInCurrentWeek(_ date: Date, calendar: Calendar, now: Date) -> Bool {
        calendar.component(.weekOfYear, from: date) == calendar.component(.weekOfYear, from: now) &&
        calendar.component(.yearForWeekOfYear, from: date) == calendar.component(.yearForWeekOfYear, from: now)
    }

    /// Produces a sortable week key: "2026-W11"
    ///
    /// Uses `yearForWeekOfYear` for correct year assignment at year boundaries,
    /// and zero-pads the week number for lexicographic sorting.
    private func weekKey(for date: Date, calendar: Calendar) -> String {
        let year = calendar.component(.yearForWeekOfYear, from: date)
        let week = calendar.component(.weekOfYear, from: date)
        return String(format: "%04d-W%02d", year, week)
    }

    /// Produces a sortable month key: "2026-03"
    ///
    /// Zero-pads the month number for lexicographic sorting.
    private func monthKey(for date: Date, calendar: Calendar) -> String {
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        return String(format: "%04d-%02d", year, month)
    }
}

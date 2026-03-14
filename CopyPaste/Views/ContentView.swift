import SwiftUI
import SwiftData

/// Toggle between List (temporal hierarchy) and Weeks (ISO week) grouping.
enum ViewMode: String, CaseIterable {
    case list = "List"
    case weeks = "Weeks"
}

/// A group of clipboard entries under a shared temporal header.
struct TimelineSection: Identifiable {
    let id: String
    let title: String
    let entries: [ClipboardEntry]
}

/// The single screen: a sectioned timeline of clipboard entries with Clear All support.
struct ContentView: View {

    @Query(sort: \ClipboardEntry.timestamp, order: .reverse)
    private var entries: [ClipboardEntry]

    @Environment(\.modelContext) private var modelContext

    var monitor: ClipboardMonitor

    @State private var viewMode: ViewMode = .list

    /// Two-stage alert chain for Clear All.
    @State private var showClearFirstAlert = false
    @State private var showClearSecondAlert = false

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
                ToolbarItem(placement: .topBarLeading) {
                    if !entries.isEmpty {
                        Button {
                            showClearFirstAlert = true
                        } label: {
                            Image(systemName: "trash")
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    viewModePicker
                }
            }
            .alert("Clear All Clipboard History?", isPresented: $showClearFirstAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Clear All", role: .destructive) {
                    showClearSecondAlert = true
                }
            }
            .alert("This cannot be undone. Delete all entries?", isPresented: $showClearSecondAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Delete Everything", role: .destructive) {
                    deleteAllEntries()
                }
            }
            .overlay(alignment: .bottom) {
                toastOverlay
            }
        }
    }

    // MARK: - View Mode Picker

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

    // MARK: - Toast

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

    // MARK: - Clear All

    private func deleteAllEntries() {
        do {
            try modelContext.delete(model: ClipboardEntry.self)
            try modelContext.save()
        } catch {
            // SwiftData delete failure — non-fatal, entries remain
        }
    }

    // MARK: - Sections

    private var sections: [TimelineSection] {
        switch viewMode {
        case .list: return listModeSections
        case .weeks: return weeksModeSections
        }
    }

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

        for key in recentWeeks.keys.sorted(by: >) {
            guard let weekEntries = recentWeeks[key], let first = weekEntries.first else { continue }
            let title = RelativeTimeFormatter.weekRangeString(for: first.timestamp)
            result.append(TimelineSection(id: "week-\(key)", title: title, entries: weekEntries))
        }

        for key in olderMonths.keys.sorted(by: >) {
            guard let monthEntries = olderMonths[key], let first = monthEntries.first else { continue }
            let title = RelativeTimeFormatter.monthYearString(for: first.timestamp)
            result.append(TimelineSection(id: "month-\(key)", title: title, entries: monthEntries))
        }

        return result
    }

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

        for key in weekBuckets.keys.sorted(by: >) {
            guard let weekEntries = weekBuckets[key], let first = weekEntries.first else { continue }
            let title = RelativeTimeFormatter.weekRangeString(for: first.timestamp)
            result.append(TimelineSection(id: "week-\(key)", title: title, entries: weekEntries))
        }

        return result
    }

    // MARK: - Date Helpers

    private func isInCurrentWeek(_ date: Date, calendar: Calendar, now: Date) -> Bool {
        calendar.component(.weekOfYear, from: date) == calendar.component(.weekOfYear, from: now) &&
        calendar.component(.yearForWeekOfYear, from: date) == calendar.component(.yearForWeekOfYear, from: now)
    }

    private func weekKey(for date: Date, calendar: Calendar) -> String {
        let year = calendar.component(.yearForWeekOfYear, from: date)
        let week = calendar.component(.weekOfYear, from: date)
        return String(format: "%04d-W%02d", year, week)
    }

    private func monthKey(for date: Date, calendar: Calendar) -> String {
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        return String(format: "%04d-%02d", year, month)
    }
}

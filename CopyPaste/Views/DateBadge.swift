import SwiftUI

// MARK: - DateBadge
/// A calendar-page metaphor showing temporal hierarchy: Month > Day > Weekday > Time.
///
/// ## Visual Hierarchy — "Hypertime Datastamp" (System Directive #4)
/// The badge uses four tiers of typographic emphasis plus contextual metadata:
/// 1. **Week number** — `.system(size: 9, .monospaced)` in tertiary (contextual anchor)
/// 2. **Month** — `.caption2.bold()` in accent blue (highest color emphasis)
/// 3. **Day** — `.title3.weight(.semibold)` in primary (largest, most readable)
/// 4. **Weekday** — `.caption2` in secondary (calendar context)
/// 5. **Time** — `.system(size: 10, .monospaced)` in tertiary (precise temporal position)
/// 6. **Year** — `.system(size: 9)` in tertiary (only for entries older than current year)
///
/// This creates an instantly scannable timeline when entries stack vertically,
/// giving users full temporal context at a glance. The monospaced time and week
/// ensure consistent column alignment across different values.
///
/// ## SwiftUI Pattern: Computed Properties for Formatting
/// Each formatted string is a computed property that creates a DateFormatter.
/// While this creates a new formatter per render, SwiftUI's diffing ensures
/// these only recompute when the `date` value actually changes. For clipboard
/// history volumes (hundreds, not thousands), this is well within budget.

struct DateBadge: View {

    let date: Date

    private var calendar: Calendar { Calendar.current }

    var body: some View {
        VStack(spacing: 2) {
            // Tier 0: Week number — "W11", subtle context at the top
            Text(weekNumberString)
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(.tertiary)

            // Tier 1: Month — strongest visual anchor via color + weight
            Text(monthString)
                .font(.caption2.bold())
                .foregroundStyle(.blue)
                .textCase(.uppercase)

            // Tier 2: Day number — largest element, immediate readability
            Text(dayString)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)

            // Tier 3: Weekday — contextual, standard emphasis
            Text(weekdayString)
                .font(.caption2)
                .foregroundStyle(.secondary)

            // Tier 4: Time — precise temporal placement, monospaced for alignment
            Text(timeString)
                .font(.system(size: 10, weight: .regular, design: .monospaced))
                .foregroundStyle(.tertiary)

            // Tier 5: Year — only shown for entries from a previous year
            if showYear {
                Text(yearString)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: 52)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDateString)
    }

    // MARK: - Formatted Strings

    /// ISO week number: "W11", "W1", "W52"
    ///
    /// Uses `Calendar.component(.weekOfYear)` which follows the calendar's
    /// first-day-of-week setting (Sunday in US, Monday in ISO 8601).
    private var weekNumberString: String {
        let week = calendar.component(.weekOfYear, from: date)
        return "W\(week)"
    }

    /// Three-letter month abbreviation: "MAR", "JAN", etc.
    private var monthString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        return formatter.string(from: date)
    }

    /// Day of month as digits: "14", "1", "28"
    private var dayString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d"
        return formatter.string(from: date)
    }

    /// Three-letter weekday: "Mon", "Tue", etc.
    private var weekdayString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    }

    /// Short time: "3:42 PM", "11:05 AM"
    ///
    /// Uses `h:mm a` format (12-hour with AM/PM). The system will override
    /// this to 24-hour format if the user has that preference set in Settings.
    private var timeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }

    /// Four-digit year: "2025", "2026"
    private var yearString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy"
        return formatter.string(from: date)
    }

    /// Whether to display the year (entries from a previous calendar year).
    ///
    /// Compares the entry's year component against the current year.
    /// This keeps the badge compact for recent entries while providing
    /// essential context for older ones.
    private var showYear: Bool {
        calendar.component(.year, from: date) != calendar.component(.year, from: .now)
    }

    /// Full date + time for VoiceOver: "Friday, March 14, 2026 at 3:42 PM"
    private var accessibilityDateString: String {
        date.formatted(date: .complete, time: .shortened)
    }
}

#Preview {
    HStack(spacing: 20) {
        DateBadge(date: .now)
        DateBadge(date: .now.addingTimeInterval(-86400))
        DateBadge(date: .now.addingTimeInterval(-86400 * 7))
        DateBadge(date: .now.addingTimeInterval(-86400 * 400))
    }
    .padding()
}

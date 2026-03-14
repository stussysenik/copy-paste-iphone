import Foundation

// MARK: - RelativeTimeFormatter
/// Produces human-readable relative timestamps and week-aware date formatting.
///
/// ## Why Not RelativeDateTimeFormatter?
/// Apple's `RelativeDateTimeFormatter` produces verbose output ("5 minutes ago")
/// and doesn't support the ultra-compact format we need for the card UI.
/// This custom formatter gives us precise control over thresholds and brevity.
///
/// ## Thresholds
/// | Elapsed         | Output            |
/// |----------------|-------------------|
/// | < 60 seconds   | "Just now"        |
/// | < 60 minutes   | "Xm ago"          |
/// | < 24 hours     | "Xh ago"          |
/// | Yesterday       | "Yesterday"       |
/// | Older           | "Mon, Mar 10"     |
///
/// ## Week-Aware Formatting (Hypertime)
/// Additional static methods provide ISO week numbers and week range strings
/// for the Weeks view mode:
/// - Week number: `weekNumber(for:)` → 11
/// - Week range: `weekRangeString(for:)` → "Week 11 · Mar 10–16"
/// - Month-year: `monthYearString(for:)` → "March 2026"

enum RelativeTimeFormatter {

    /// Returns a compact, human-friendly relative time string.
    ///
    /// - Parameter date: The timestamp to format relative to now.
    /// - Returns: A short string like "Just now", "3m ago", or "Mon, Mar 10".
    static func string(for date: Date) -> String {
        let now = Date.now
        let elapsed = now.timeIntervalSince(date)
        let calendar = Calendar.current

        // Future dates (clock skew) → treat as just now
        guard elapsed >= 0 else { return "Just now" }

        // Under 60 seconds
        if elapsed < 60 {
            return "Just now"
        }

        // Under 60 minutes
        if elapsed < 3_600 {
            let minutes = Int(elapsed / 60)
            return "\(minutes)m ago"
        }

        // Under 24 hours
        if elapsed < 86_400 {
            let hours = Int(elapsed / 3_600)
            return "\(hours)h ago"
        }

        // Yesterday check (locale-aware via Calendar)
        if calendar.isDateInYesterday(date) {
            return "Yesterday"
        }

        // Older: abbreviated weekday + month + day → "Mon, Mar 10"
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE, MMM d"
        return formatter.string(from: date)
    }

    // MARK: - Week-Aware Formatting

    /// Returns the ISO week number for a given date.
    ///
    /// Uses `Calendar.component(.weekOfYear)` which follows the system calendar's
    /// first-day-of-week setting. In the US locale, weeks start on Sunday;
    /// in ISO 8601, weeks start on Monday.
    ///
    /// - Parameter date: The date to extract the week number from.
    /// - Returns: The week number (1–53).
    static func weekNumber(for date: Date) -> Int {
        Calendar.current.component(.weekOfYear, from: date)
    }

    /// Returns a formatted week range string: "Week 11 · Mar 10–16"
    ///
    /// Computes the start and end of the calendar week containing the given date,
    /// then formats them into a human-readable range. Handles cross-month
    /// boundaries gracefully (e.g., "Week 9 · Feb 28–Mar 6").
    ///
    /// ## Calendar API: `dateInterval(of:for:)`
    /// This Foundation method returns the start date and duration of the calendar
    /// unit containing a given date. For `.weekOfYear`, it gives us the Monday–Sunday
    /// (or Sunday–Saturday) range depending on locale.
    ///
    /// - Parameter date: Any date within the desired week.
    /// - Returns: A string like "Week 11 · Mar 10–16".
    static func weekRangeString(for date: Date) -> String {
        let calendar = Calendar.current
        let week = calendar.component(.weekOfYear, from: date)

        // Find the start and end of the calendar week
        guard let weekInterval = calendar.dateInterval(of: .weekOfYear, for: date) else {
            return "Week \(week)"
        }

        let start = weekInterval.start
        // End of week = start + 6 days (dateInterval.end is the start of the next week)
        let end = calendar.date(byAdding: .day, value: 6, to: start) ?? date

        let monthDayFormatter = DateFormatter()
        monthDayFormatter.dateFormat = "MMM d"

        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "d"

        let startMonth = calendar.component(.month, from: start)
        let endMonth = calendar.component(.month, from: end)

        if startMonth == endMonth {
            // Same month: "Week 11 · Mar 10–16"
            let range = "\(monthDayFormatter.string(from: start))–\(dayFormatter.string(from: end))"
            return "Week \(week) · \(range)"
        } else {
            // Cross-month: "Week 9 · Feb 28–Mar 6"
            let range = "\(monthDayFormatter.string(from: start))–\(monthDayFormatter.string(from: end))"
            return "Week \(week) · \(range)"
        }
    }

    /// Returns a month-year section header: "March 2026"
    ///
    /// Uses `MMMM yyyy` format for full month name + four-digit year.
    /// This provides unambiguous temporal context for older clipboard entries.
    ///
    /// - Parameter date: Any date within the desired month.
    /// - Returns: A string like "March 2026" or "February 2025".
    static func monthYearString(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: date)
    }
}

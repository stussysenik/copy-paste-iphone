import Foundation

/// Compact relative timestamps and week-aware date formatting.
enum RelativeTimeFormatter {

    // MARK: - Static Formatters

    private static let weekdayMonthDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE, MMM d"
        return f
    }()

    private static let monthDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f
    }()

    private static let dayOnlyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d"
        return f
    }()

    private static let monthYearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f
    }()

    // MARK: - Relative Time

    /// Returns a compact relative time string: "Just now", "3m ago", "2h ago", "Yesterday", or "Mon, Mar 10".
    static func string(for date: Date) -> String {
        let elapsed = Date.now.timeIntervalSince(date)
        guard elapsed >= 0 else { return "Just now" }

        if elapsed < 60 { return "Just now" }
        if elapsed < 3_600 { return "\(Int(elapsed / 60))m ago" }
        if elapsed < 86_400 { return "\(Int(elapsed / 3_600))h ago" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }

        return weekdayMonthDayFormatter.string(from: date)
    }

    // MARK: - Week-Aware Formatting

    /// ISO week number for a date.
    static func weekNumber(for date: Date) -> Int {
        Calendar.current.component(.weekOfYear, from: date)
    }

    /// Week range header: "Week 11 · Mar 10–16".
    static func weekRangeString(for date: Date) -> String {
        let calendar = Calendar.current
        let week = calendar.component(.weekOfYear, from: date)

        guard let weekInterval = calendar.dateInterval(of: .weekOfYear, for: date) else {
            return "Week \(week)"
        }

        let start = weekInterval.start
        let end = calendar.date(byAdding: .day, value: 6, to: start) ?? date

        let startMonth = calendar.component(.month, from: start)
        let endMonth = calendar.component(.month, from: end)

        if startMonth == endMonth {
            return "Week \(week) · \(monthDayFormatter.string(from: start))–\(dayOnlyFormatter.string(from: end))"
        } else {
            return "Week \(week) · \(monthDayFormatter.string(from: start))–\(monthDayFormatter.string(from: end))"
        }
    }

    /// Month-year header: "March 2026".
    static func monthYearString(for date: Date) -> String {
        monthYearFormatter.string(from: date)
    }
}

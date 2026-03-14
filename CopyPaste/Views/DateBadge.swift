import SwiftUI

/// Calendar-page metaphor showing Month > Day > Weekday > Time hierarchy.
struct DateBadge: View {

    let date: Date

    private var calendar: Calendar { Calendar.current }

    // MARK: - Static Formatters (allocated once, ~6x faster than per-access creation)

    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM"
        return f
    }()

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d"
        return f
    }()

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f
    }()

    private static let yearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy"
        return f
    }()

    var body: some View {
        VStack(spacing: 2) {
            Text(weekNumberString)
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(.tertiary)

            Text(monthString)
                .font(.caption2.bold())
                .foregroundStyle(.blue)
                .textCase(.uppercase)

            Text(dayString)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)

            Text(weekdayString)
                .font(.caption2)
                .foregroundStyle(.secondary)

            Text(timeString)
                .font(.system(size: 10, weight: .regular, design: .monospaced))
                .foregroundStyle(.tertiary)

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

    private var weekNumberString: String {
        "W\(calendar.component(.weekOfYear, from: date))"
    }

    private var monthString: String { Self.monthFormatter.string(from: date) }
    private var dayString: String { Self.dayFormatter.string(from: date) }
    private var weekdayString: String { Self.weekdayFormatter.string(from: date) }
    private var timeString: String { Self.timeFormatter.string(from: date) }
    private var yearString: String { Self.yearFormatter.string(from: date) }

    private var showYear: Bool {
        calendar.component(.year, from: date) != calendar.component(.year, from: .now)
    }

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

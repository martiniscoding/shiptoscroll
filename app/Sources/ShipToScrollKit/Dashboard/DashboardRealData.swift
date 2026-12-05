import Foundation

/// Builds the dashboard's numbers out of what we actually recorded
/// (CLAUDE.md section 5.3: only show data we already track, never invent
/// estimates).
///
/// Everything here comes from two arrays in the store: `history`, the time
/// and bonuses earned, and `scrollHistory`, the time spent on distractions.
/// Where there is nothing recorded, the number is zero and the view says so,
/// rather than guessing.
extension DashboardStats {

    static func from(store: Store, range: Range, now: Date = Date()) -> DashboardStats {
        let settings = store.state.settings
        let boundary = settings.dayBoundary
        let zone = TimeZone.current

        let window = Self.window(for: range, now: now, boundary: boundary, zone: zone)
        let previous = Self.window(for: range, now: window.start.addingTimeInterval(-1),
                                   boundary: boundary, zone: zone)

        let earned = store.state.history.filter { window.contains($0.at) }
        let scrolled = store.state.scrollHistory.filter { window.contains($0.at) }
        let earnedBefore = store.state.history.filter { previous.contains($0.at) }
        let scrolledBefore = store.state.scrollHistory.filter { previous.contains($0.at) }

        let builtSeconds = earned.reduce(0) { $0 + $1.seconds }
        let scrolledSeconds = scrolled.reduce(0) { $0 + $1.seconds }
        let builtBefore = earnedBefore.reduce(0) { $0 + $1.seconds }
        let scrolledBeforeTotal = scrolledBefore.reduce(0) { $0 + $1.seconds }

        var stats = DashboardStats.sample(for: range)
        stats.range = range
        stats.dateRange = Self.describe(window, range: range)
        stats.builtSeconds = builtSeconds
        stats.scrolledSeconds = scrolledSeconds
        stats.builtDelta = builtBefore > 0 ? builtSeconds - builtBefore : nil
        stats.scrolledDelta = scrolledBeforeTotal > 0 ? scrolledSeconds - scrolledBeforeTotal : nil
        stats.previousShipRatio = scrolledBeforeTotal > 0
            ? Double(builtBefore) / Double(scrolledBeforeTotal)
            : nil

        stats.pushes = earned.filter { $0.label.hasPrefix("Pushed to") }.count
        stats.repoCount = store.state.repoPaths.count
        stats.problemsSolved = earned.filter { $0.label.hasPrefix("Solved") }.count
        stats.solvedDetail = nil
        stats.mehCount = earned.filter { $0.label == "Emergency pass" }.count

        stats.earnedSeconds = builtSeconds
        stats.spentSeconds = scrolledSeconds
        stats.streakDays = Self.streak(in: store.state.history, boundary: boundary,
                                       zone: zone, now: now)

        stats.built = group(earned)
        stats.scrolled = group(scrolled)
        stats.days = buckets(for: range, window: window, earned: earned,
                             scrolled: scrolled, zone: zone)
        stats.bestDay = stats.days.max { $0.builtSeconds < $1.builtSeconds }
            .flatMap { $0.builtSeconds > 0 ? $0.label : nil }
        return stats
    }

    // MARK: Windows

    private static func window(for range: Range, now: Date,
                               boundary: DayBoundary, zone: TimeZone) -> DateInterval {
        // Days are measured from the user's own day boundary, not midnight,
        // so the dashboard agrees with the vault about what "today" means.
        let startOfToday = dayStart(containing: now, boundary: boundary, zone: zone)
        switch range {
        case .today:
            return DateInterval(start: startOfToday, duration: 86_400)
        case .week:
            return DateInterval(start: startOfToday.addingTimeInterval(-6 * 86_400),
                                duration: 7 * 86_400)
        case .month:
            return DateInterval(start: startOfToday.addingTimeInterval(-29 * 86_400),
                                duration: 30 * 86_400)
        }
    }

    /// The instant the ShipToScroll day containing `date` began.
    private static func dayStart(containing date: Date,
                                 boundary: DayBoundary, zone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let shifted = date.addingTimeInterval(-Double(boundary.startHour) * 3600)
        let midnight = calendar.startOfDay(for: shifted)
        return midnight.addingTimeInterval(Double(boundary.startHour) * 3600)
    }

    private static func describe(_ window: DateInterval, range: Range) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = range == .today ? "EEEE d MMMM" : "d MMMM"
        if range == .today { return formatter.string(from: window.start) }
        let last = window.end.addingTimeInterval(-86_400)
        return "\(formatter.string(from: window.start)) to \(formatter.string(from: last))"
    }

    // MARK: Grouping

    /// "Where you built" and "Where you scrolled", biggest first.
    private static func group(_ records: [EarnRecord]) -> [Source] {
        var totals: [String: Int] = [:]
        for record in records {
            // Pushes are listed by repo, which is already in the label.
            totals[record.label, default: 0] += record.seconds
        }
        return totals
            .map { Source(name: $0.key, seconds: $0.value) }
            .sorted { $0.seconds > $1.seconds }
            .prefix(6)
            .map { $0 }
    }

    /// The bars of the built-versus-scrolled chart.
    private static func buckets(for range: Range, window: DateInterval,
                                earned: [EarnRecord], scrolled: [EarnRecord],
                                zone: TimeZone) -> [Day] {
        let count: Int, step: TimeInterval, format: String
        switch range {
        case .today: count = 12; step = 2 * 3600;  format = "ha"
        case .week:  count = 7;  step = 86_400;    format = "EEE"
        case .month: count = 5;  step = 6 * 86_400; format = "d MMM"
        }

        let formatter = DateFormatter()
        formatter.timeZone = zone
        formatter.dateFormat = format

        return (0..<count).map { index in
            let start = window.start.addingTimeInterval(Double(index) * step)
            let slot = DateInterval(start: start, duration: step)
            return Day(label: formatter.string(from: start),
                       builtSeconds: earned.filter { slot.contains($0.at) }
                           .reduce(0) { $0 + $1.seconds },
                       scrolledSeconds: scrolled.filter { slot.contains($0.at) }
                           .reduce(0) { $0 + $1.seconds })
        }
    }

    /// Consecutive days up to today with at least one earned event.
    private static func streak(in history: [EarnRecord], boundary: DayBoundary,
                               zone: TimeZone, now: Date) -> Int {
        let days = Set(history.filter(\.isEarned).map {
            boundary.dayKey(for: $0.at, in: zone)
        })
        var count = 0
        var cursor = now
        if !days.contains(boundary.dayKey(for: cursor, in: zone)) {
            cursor = cursor.addingTimeInterval(-86_400)
        }
        while days.contains(boundary.dayKey(for: cursor, in: zone)) {
            count += 1
            cursor = cursor.addingTimeInterval(-86_400)
        }
        return count
    }
}

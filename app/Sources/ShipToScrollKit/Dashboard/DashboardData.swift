import SwiftUI

/// Everything the dashboard window draws, in one plain value type.
///
/// This step of the build is the screen only. The numbers below come from
/// `DashboardStats.sample(for:)`, exactly the way the onboarding lists started
/// as sample data: when `StatsStore` lands it fills this same struct out of
/// the local event log and not one view changes.
///
/// CLAUDE.md 5.3: only ever show what we actually track. Every field here maps
/// to an event we record (a push, a block of coding seconds, a drain, a solve,
/// a blocked visit), so nothing on screen is an estimate.
struct DashboardStats {

    /// Which slice of history the window is showing.
    enum Range: String, CaseIterable, Hashable {
        case today, week, month

        var label: String {
            switch self {
            case .today: return "Today"
            case .week: return "Week"
            case .month: return "Month"
            }
        }

        /// The serif heading at the top left.
        var title: String {
            switch self {
            case .today: return "Today"
            case .week: return "This week"
            case .month: return "This month"
            }
        }

        /// Used in the comparison lines ("+2h 10m vs last week").
        var previousLabel: String {
            switch self {
            case .today: return "yesterday"
            case .week: return "last week"
            case .month: return "last month"
            }
        }

        /// One bar of the chart covers an hour, a day or a week.
        var chartUnit: String {
            switch self {
            case .today: return "by hour"
            case .week: return "by day"
            case .month: return "by week"
            }
        }

        var shareTitle: String {
            switch self {
            case .today: return "Share my day"
            case .week: return "Share my week"
            case .month: return "Share my month"
            }
        }
    }

    /// One day's pair of bars in the chart.
    struct Day: Identifiable, Hashable {
        let id = UUID()
        var label: String        // "Wed"
        var builtSeconds: Int
        var scrolledSeconds: Int
    }

    /// One row of "Where you built" / "Where you scrolled".
    struct Source: Identifiable, Hashable {
        let id = UUID()
        var name: String
        var seconds: Int
    }

    var range: Range
    var dateRange: String            // "25 November to 1 December"

    var builtSeconds: Int
    var scrolledSeconds: Int
    /// Change against the previous period, in seconds. Signed; nil when we
    /// have no history that far back yet, in which case the line is hidden.
    var builtDelta: Int?
    var scrolledDelta: Int?

    var streakDays: Int
    var bestDay: String?

    var pushes: Int
    var repoCount: Int

    var problemsSolved: Int
    var solvedDetail: String?        // "4 LeetCode, 2 Codeforces"

    /// How often a blocked site or app was opened while the vault was empty.
    var mehCount: Int

    var previousShipRatio: Double?

    var days: [Day]
    var built: [Source]
    var scrolled: [Source]

    /// The two vault totals under the chart.
    var earnedSeconds: Int
    var spentSeconds: Int

    /// Built time divided by scrolled time. Nil when nothing was scrolled:
    /// dividing by zero would give an infinite ratio, which is not a number
    /// worth printing, so the card says so in words instead.
    var shipRatio: Double? {
        guard scrolledSeconds > 0 else { return nil }
        return Double(builtSeconds) / Double(scrolledSeconds)
    }
}

// MARK: - Formatting

/// The one place durations turn into text, so "18h 42m" reads the same in the
/// cards, the chart and the footer.
enum Format {
    /// 67_320 -> "18h 42m", 2_400 -> "40m", 0 -> "0m".
    static func duration(_ seconds: Int) -> String {
        let total = max(0, seconds) / 60
        let hours = total / 60
        let minutes = total % 60
        if hours == 0 { return "\(minutes)m" }
        // Minutes are padded once there are hours, so columns of times line up.
        return String(format: "%dh %02dm", hours, minutes)
    }

    /// A signed change: "+2h 10m", "-1h 05m". The minus is a true minus sign
    /// (U+2212), not a hyphen, so it matches the weight of the plus.
    static func signedDuration(_ seconds: Int) -> String {
        let sign = seconds < 0 ? "\u{2212}" : "+"
        return sign + duration(abs(seconds))
    }

    /// "4.8x" for the ship ratio. One decimal is enough; 10x and over drop it.
    static func ratio(_ value: Double) -> String {
        value >= 10 ? String(format: "%.0f", value) : String(format: "%.1f", value)
    }
}

// MARK: - Sample data

extension DashboardStats {
    /// Stand-in history until `StatsStore` exists. Dev only.
    static func sample(for range: Range) -> DashboardStats {
        switch range {
        case .today:
            return DashboardStats(
                range: .today,
                dateRange: "Wednesday 3 December",
                builtSeconds: 3 * 3600 + 12 * 60,
                scrolledSeconds: 41 * 60,
                builtDelta: 48 * 60,
                scrolledDelta: -12 * 60,
                streakDays: 12,
                bestDay: nil,
                pushes: 4,
                repoCount: 2,
                problemsSolved: 1,
                solvedDetail: "1 LeetCode",
                mehCount: 6,
                previousShipRatio: 3.6,
                days: [
                    .init(label: "9am", builtSeconds: 52 * 60, scrolledSeconds: 4 * 60),
                    .init(label: "10am", builtSeconds: 58 * 60, scrolledSeconds: 0),
                    .init(label: "11am", builtSeconds: 36 * 60, scrolledSeconds: 11 * 60),
                    .init(label: "12pm", builtSeconds: 9 * 60, scrolledSeconds: 15 * 60),
                    .init(label: "1pm", builtSeconds: 0, scrolledSeconds: 0),
                    .init(label: "2pm", builtSeconds: 44 * 60, scrolledSeconds: 3 * 60),
                    .init(label: "3pm", builtSeconds: 33 * 60, scrolledSeconds: 8 * 60),
                ],
                built: [
                    .init(name: "Cursor", seconds: 1 * 3600 + 28 * 60),
                    .init(name: "VS Code", seconds: 54 * 60),
                    .init(name: "Terminal", seconds: 30 * 60),
                    .init(name: "LeetCode", seconds: 20 * 60),
                ],
                scrolled: [
                    .init(name: "x.com", seconds: 26 * 60),
                    .init(name: "YouTube", seconds: 15 * 60),
                ],
                earnedSeconds: 63 * 60,
                spentSeconds: 41 * 60
            )

        case .week:
            return DashboardStats(
                range: .week,
                dateRange: "25 November to 1 December",
                builtSeconds: 18 * 3600 + 42 * 60,
                scrolledSeconds: 3 * 3600 + 52 * 60,
                builtDelta: 2 * 3600 + 10 * 60,
                scrolledDelta: -(1 * 3600 + 5 * 60),
                streakDays: 12,
                bestDay: "Saturday",
                pushes: 23,
                repoCount: 3,
                problemsSolved: 6,
                solvedDetail: "4 LeetCode, 2 Codeforces",
                mehCount: 41,
                previousShipRatio: 3.1,
                days: [
                    .init(label: "Wed", builtSeconds: 2 * 3600 + 24 * 60, scrolledSeconds: 37 * 60),
                    .init(label: "Thu", builtSeconds: 3 * 3600 + 6 * 60, scrolledSeconds: 28 * 60),
                    .init(label: "Fri", builtSeconds: 1 * 3600 + 48 * 60, scrolledSeconds: 51 * 60),
                    .init(label: "Sat", builtSeconds: 4 * 3600 + 6 * 60, scrolledSeconds: 18 * 60),
                    .init(label: "Sun", builtSeconds: 2 * 3600 + 42 * 60, scrolledSeconds: 34 * 60),
                    .init(label: "Mon", builtSeconds: 2 * 3600 + 30 * 60, scrolledSeconds: 40 * 60),
                    .init(label: "Tue", builtSeconds: 1 * 3600 + 36 * 60, scrolledSeconds: 24 * 60),
                ],
                built: [
                    .init(name: "VS Code", seconds: 8 * 3600 + 20 * 60),
                    .init(name: "Cursor", seconds: 3 * 3600 + 40 * 60),
                    .init(name: "LeetCode", seconds: 2 * 3600 + 30 * 60),
                    .init(name: "Terminal", seconds: 2 * 3600 + 10 * 60),
                    .init(name: "Xcode", seconds: 2 * 3600 + 2 * 60),
                ],
                scrolled: [
                    .init(name: "x.com", seconds: 1 * 3600 + 52 * 60),
                    .init(name: "YouTube", seconds: 1 * 3600 + 20 * 60),
                    .init(name: "Reddit", seconds: 40 * 60),
                ],
                earnedSeconds: 11 * 3600 + 55 * 60,
                spentSeconds: 3 * 3600 + 52 * 60
            )

        case .month:
            return DashboardStats(
                range: .month,
                dateRange: "4 November to 3 December",
                builtSeconds: 74 * 3600 + 15 * 60,
                scrolledSeconds: 17 * 3600 + 6 * 60,
                builtDelta: 6 * 3600 + 40 * 60,
                scrolledDelta: -(2 * 3600 + 20 * 60),
                streakDays: 12,
                bestDay: "Saturday",
                pushes: 96,
                repoCount: 5,
                problemsSolved: 24,
                solvedDetail: "15 LeetCode, 9 Codeforces",
                mehCount: 163,
                previousShipRatio: 3.7,
                days: [
                    .init(label: "W1", builtSeconds: 16 * 3600 + 20 * 60, scrolledSeconds: 4 * 3600 + 50 * 60),
                    .init(label: "W2", builtSeconds: 19 * 3600 + 5 * 60, scrolledSeconds: 4 * 3600 + 10 * 60),
                    .init(label: "W3", builtSeconds: 20 * 3600 + 8 * 60, scrolledSeconds: 4 * 3600 + 14 * 60),
                    .init(label: "W4", builtSeconds: 18 * 3600 + 42 * 60, scrolledSeconds: 3 * 3600 + 52 * 60),
                ],
                built: [
                    .init(name: "VS Code", seconds: 31 * 3600 + 10 * 60),
                    .init(name: "Cursor", seconds: 16 * 3600 + 25 * 60),
                    .init(name: "Terminal", seconds: 10 * 3600 + 5 * 60),
                    .init(name: "LeetCode", seconds: 9 * 3600 + 20 * 60),
                    .init(name: "Xcode", seconds: 7 * 3600 + 15 * 60),
                ],
                scrolled: [
                    .init(name: "x.com", seconds: 8 * 3600 + 12 * 60),
                    .init(name: "YouTube", seconds: 5 * 3600 + 34 * 60),
                    .init(name: "Reddit", seconds: 2 * 3600 + 20 * 60),
                    .init(name: "Instagram", seconds: 1 * 3600),
                ],
                earnedSeconds: 48 * 3600 + 30 * 60,
                spentSeconds: 17 * 3600 + 6 * 60
            )
        }
    }
}

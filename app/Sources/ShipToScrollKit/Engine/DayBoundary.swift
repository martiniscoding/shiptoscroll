import Foundation

/// Which "ShipToScroll day" an instant belongs to.
///
/// The day does not start at midnight. It starts at a user-chosen hour,
/// 4:00 AM by default, so that coding past midnight still counts for the day
/// the user thinks of as today (CLAUDE.md section 3.2). Everything else hangs
/// off this one boundary: the vault reset, the daily limit, streaks and the
/// dashboard's idea of "today".
public struct DayBoundary: Equatable, Sendable {

    /// Hour of the local day the new day begins at, 0...23. Default 4 (4 AM).
    public var startHour: Int

    public init(startHour: Int = 4) {
        self.startHour = min(max(startHour, 0), 23)
    }

    /// A stable identifier for the day an instant falls in, as `yyyy-MM-dd`
    /// of the *calendar* date the ShipToScroll day started on.
    ///
    /// So with a 4 AM start, 2 AM on the 5th still belongs to day "the 4th",
    /// because that day runs from 4 AM on the 4th to 4 AM on the 5th.
    public func dayKey(for instant: Date, in timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone

        // Step back by the start hour, then take the calendar date. An
        // instant before the boundary lands on the previous date, which is
        // exactly the day it belongs to.
        let shifted = instant.addingTimeInterval(-Double(startHour) * 3600)
        let parts = calendar.dateComponents([.year, .month, .day], from: shifted)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// A stable identifier for the month an instant falls in, used by the
    /// emergency-pass allowance (3 per month, CLAUDE.md section 3.3). It uses
    /// the same shifted clock so a pass used at 2 AM on the 1st belongs to
    /// the month that is ending, not the one starting.
    public func monthKey(for instant: Date, in timeZone: TimeZone) -> String {
        String(dayKey(for: instant, in: timeZone).prefix(7))
    }
}

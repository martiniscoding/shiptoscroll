import Foundation

/// A source of "now".
///
/// `VaultEngine` never calls `Date()` itself (CLAUDE.md section 8: time is
/// injected, not read from the clock). That is what makes the day boundary,
/// the daily limit and the monthly pass allowance testable without waiting
/// for real hours to pass.
public protocol Clock: Sendable {
    var now: Date { get }
    /// The user's local time zone. Travelling changes it, and the day
    /// boundary follows (CLAUDE.md section 3.2).
    var timeZone: TimeZone { get }
}

/// The real clock, used by the app.
public struct SystemClock: Clock {
    public init() {}
    public var now: Date { Date() }
    public var timeZone: TimeZone { .current }
}

/// A clock the tests drive by hand.
public final class TestClock: Clock, @unchecked Sendable {
    public var now: Date
    public var timeZone: TimeZone

    public init(_ now: Date, timeZone: TimeZone = TimeZone(identifier: "UTC")!) {
        self.now = now
        self.timeZone = timeZone
    }

    /// Moves time forward. Minutes rather than seconds because almost
    /// everything in this app is measured in minutes.
    public func advance(minutes: Double) {
        now = now.addingTimeInterval(minutes * 60)
    }

    public func advance(hours: Double) {
        advance(minutes: hours * 60)
    }

    public func advance(days: Int) {
        advance(hours: Double(days) * 24)
    }
}

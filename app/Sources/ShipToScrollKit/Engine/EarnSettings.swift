import Foundation

/// Every number the user can change (CLAUDE.md section 3.3). The defaults
/// here are the ones the spec names; Settings writes to the same struct.
public struct EarnSettings: Codable, Equatable, Sendable {

    /// Vault time added by one `git push`. Default 15 minutes.
    public var minutesPerPush: Int = 15

    /// Vault time earned per hour of productive time. Default 15 minutes,
    /// i.e. one minute of vault per four minutes of work.
    public var minutesPerProductiveHour: Int = 15

    /// Vault time added by one newly solved problem. Default 15 minutes.
    public var minutesPerSolve: Int = 15

    /// The most that can be earned in one day, in minutes. `nil` is "no
    /// limit". Default 3 hours. This is the only backstop against farming
    /// and that is deliberate (CLAUDE.md section 3.1).
    public var dailyLimitMinutes: Int? = 180

    /// Hour the ShipToScroll day begins, 0...23. Default 4 (4 AM).
    public var dayStartHour: Int = 4

    /// Emergency passes allowed per month. Default 3.
    public var passesPerMonth: Int = 3

    /// Minutes one emergency pass unlocks for. Default 15.
    public var minutesPerPass: Int = 15

    /// The welcome bonus given once, on finishing onboarding. Default 15.
    public var welcomeBonusMinutes: Int = 15

    /// Seconds between productive-time ticks. Default 300 (five minutes).
    ///
    /// Debug builds shorten this so the whole loop can be tested in a couple
    /// of minutes rather than an afternoon (CLAUDE.md section 11).
    public var tickSeconds: Int = 300

    public init() {}

    /// What one tick is worth, in seconds: the hourly rate divided by the
    /// number of ticks in an hour. With the defaults, 1.25 minutes.
    public var secondsPerTick: Double {
        guard tickSeconds > 0 else { return 0 }
        let ticksPerHour = 3600.0 / Double(tickSeconds)
        return (Double(minutesPerProductiveHour) * 60.0) / ticksPerHour
    }

    public var dayBoundary: DayBoundary { DayBoundary(startHour: dayStartHour) }

    /// A settings object with everything shortened, so a developer can watch
    /// the core loop run end to end in about two minutes.
    public static var debugFast: EarnSettings {
        var s = EarnSettings()
        s.minutesPerPush = 1
        s.minutesPerProductiveHour = 60   // a tick is then worth its own length
        s.minutesPerSolve = 1
        s.tickSeconds = 10
        s.welcomeBonusMinutes = 1
        s.minutesPerPass = 1
        return s
    }
}

import Foundation

/// The vault: one balance of scroll time, and the rules for filling and
/// draining it (CLAUDE.md section 3.1).
///
/// This type is deliberately pure. It touches no macOS API, reads no clock of
/// its own and writes no files, so every rule in the spec can be tested by
/// hand in milliseconds. Everything that *does* touch the system
/// (`ActivityTracker`, `PushWatcher`, `BrowserMonitor`) ends up calling
/// `credit` or `drain` here and nowhere else.
public final class VaultEngine {

    // MARK: State

    /// Seconds of scroll time available. Never negative.
    public private(set) var balance: Double = 0

    /// Seconds earned so far in the current day, for the daily limit. Gifts
    /// (welcome bonus, emergency passes) are not counted here.
    public private(set) var earnedToday: Double = 0

    /// The day the counters above belong to, as a `DayBoundary` key.
    public private(set) var dayKey: String = ""

    /// The month `passesUsed` belongs to.
    public private(set) var monthKey: String = ""

    /// Emergency passes used in `monthKey`.
    public private(set) var passesUsed: Int = 0

    /// Every problem ever credited, so each one counts once (section 3.1).
    public private(set) var solvedProblems: Set<String> = []

    /// Today's credited events, newest last, for the menu bar list.
    public private(set) var todaysEvents: [EarnRecord] = []

    /// Day keys that had at least one *earned* event, for the streak.
    public private(set) var earnedDays: Set<String> = []

    public var settings: EarnSettings

    private let clock: Clock

    /// Called whenever the balance crosses between locked and unlocked, so
    /// the blocker can lock or release immediately rather than waiting for a
    /// poll. Set by the coordinator.
    public var onLockStateChange: ((Bool) -> Void)?

    // MARK: Lifecycle

    public init(settings: EarnSettings = EarnSettings(),
                clock: Clock = SystemClock(),
                snapshot: VaultSnapshot? = nil) {
        self.settings = settings
        self.clock = clock
        if let snapshot { restore(snapshot) }
        rollIfNeeded()
    }

    // MARK: The two questions the rest of the app asks

    /// True when the vault is empty and everything on the distractions list
    /// should be locked.
    public var isLocked: Bool { balance <= 0 }

    /// Whole seconds left, for the countdown in the menu bar.
    public var secondsLeft: Int { max(0, Int(balance.rounded())) }

    // MARK: Filling

    /// Credits an event and returns the seconds actually added, which may be
    /// less than the event is worth if the daily limit got in the way, or
    /// zero if it was refused outright (a problem already solved, a pass
    /// beyond the monthly allowance).
    @discardableResult
    public func credit(_ event: VaultEvent) -> Int {
        rollIfNeeded()
        let wasLocked = isLocked

        // A problem counts once, ever.
        if case .solve(let problem) = event {
            guard !solvedProblems.contains(problem) else { return 0 }
            solvedProblems.insert(problem)
        }

        // Passes are rationed by month, not by day.
        if case .emergencyPass = event {
            guard passesLeft > 0 else { return 0 }
            passesUsed += 1
        }

        var seconds = value(of: event)

        // The daily limit applies to earnings only, never to gifts.
        if event.countsTowardDailyLimit, let limit = settings.dailyLimitMinutes {
            let room = max(0, Double(limit) * 60 - earnedToday)
            seconds = min(seconds, room)
            guard seconds > 0 else { return 0 }
            earnedToday += seconds
            earnedDays.insert(dayKey)
        }

        guard seconds > 0 else { return 0 }
        balance += seconds

        let record = EarnRecord(at: clock.now,
                                label: event.label,
                                seconds: Int(seconds.rounded()),
                                isEarned: event.countsTowardDailyLimit)
        todaysEvents.append(record)

        reportLockChange(wasLocked: wasLocked)
        return Int(seconds.rounded())
    }

    /// What one event is worth in seconds, before the daily limit.
    private func value(of event: VaultEvent) -> Double {
        switch event {
        case .push:           return Double(settings.minutesPerPush) * 60
        case .solve:          return Double(settings.minutesPerSolve) * 60
        case .tick:           return settings.secondsPerTick
        case .welcome:        return Double(settings.welcomeBonusMinutes) * 60
        case .emergencyPass:  return Double(settings.minutesPerPass) * 60
        }
    }

    // MARK: Draining

    /// Spends vault time. Called only while something on the distractions
    /// list is actually visible (CLAUDE.md section 3.1).
    public func drain(seconds: Double) {
        guard seconds > 0, balance > 0 else { return }
        let wasLocked = isLocked
        balance = max(0, balance - seconds)
        reportLockChange(wasLocked: wasLocked)
    }

    /// "Lock now" in the menu: give up what is left.
    public func lockNow() {
        guard balance > 0 else { return }
        balance = 0
        reportLockChange(wasLocked: false)
    }

    // MARK: The day

    /// Rolls the counters over if the clock has crossed the day boundary.
    /// Safe to call as often as you like; it does nothing within a day.
    public func rollIfNeeded() {
        let boundary = settings.dayBoundary
        let today = boundary.dayKey(for: clock.now, in: clock.timeZone)
        let month = boundary.monthKey(for: clock.now, in: clock.timeZone)

        if dayKey.isEmpty {
            // First run: adopt today without wiping anything.
            dayKey = today
        } else if today != dayKey {
            // A new day. The vault clears to zero: no carryover
            // (CLAUDE.md section 3.2).
            let wasLocked = isLocked
            balance = 0
            earnedToday = 0
            todaysEvents.removeAll()
            dayKey = today
            reportLockChange(wasLocked: wasLocked)
        }

        if monthKey.isEmpty {
            monthKey = month
        } else if month != monthKey {
            passesUsed = 0
            monthKey = month
        }
    }

    // MARK: Derived numbers for the UI

    public var passesLeft: Int { max(0, settings.passesPerMonth - passesUsed) }

    /// Seconds earned today, capped for display at the daily limit.
    public var earnedTodaySeconds: Int { Int(earnedToday.rounded()) }

    /// Seconds of today's earnings that came from each kind of source, for
    /// the menu's "52 min (37 coding, 15 pushes)" line.
    public var todaysBreakdown: (time: Int, pushes: Int, solves: Int) {
        var time = 0, pushes = 0, solves = 0
        for event in todaysEvents where event.isEarned {
            if event.label.hasPrefix("Pushed to") { pushes += event.seconds }
            else if event.label.hasPrefix("Solved") { solves += event.seconds }
            else { time += event.seconds }
        }
        return (time, pushes, solves)
    }

    /// Consecutive days up to today with at least one earned event
    /// (CLAUDE.md section 3.3). Today not having earned yet does not break
    /// a streak that ran through yesterday.
    public var streak: Int {
        let boundary = settings.dayBoundary
        var count = 0
        var cursor = clock.now

        // If today has not earned yet, start counting from yesterday.
        if !earnedDays.contains(boundary.dayKey(for: cursor, in: clock.timeZone)) {
            cursor = cursor.addingTimeInterval(-86_400)
        }
        while earnedDays.contains(boundary.dayKey(for: cursor, in: clock.timeZone)) {
            count += 1
            cursor = cursor.addingTimeInterval(-86_400)
        }
        return count
    }

    // MARK: Persistence

    public var snapshot: VaultSnapshot {
        VaultSnapshot(balance: balance,
                      earnedToday: earnedToday,
                      dayKey: dayKey,
                      monthKey: monthKey,
                      passesUsed: passesUsed,
                      solvedProblems: solvedProblems,
                      todaysEvents: todaysEvents,
                      earnedDays: earnedDays)
    }

    private func restore(_ s: VaultSnapshot) {
        balance = s.balance
        earnedToday = s.earnedToday
        dayKey = s.dayKey
        monthKey = s.monthKey
        passesUsed = s.passesUsed
        solvedProblems = s.solvedProblems
        todaysEvents = s.todaysEvents
        earnedDays = s.earnedDays
    }

    // MARK: Private

    private func reportLockChange(wasLocked: Bool) {
        guard wasLocked != isLocked else { return }
        onLockStateChange?(isLocked)
    }
}

/// Everything the vault needs to survive a relaunch. Stored as JSON
/// (CLAUDE.md section 8: local only).
public struct VaultSnapshot: Codable, Equatable, Sendable {
    public var balance: Double
    public var earnedToday: Double
    public var dayKey: String
    public var monthKey: String
    public var passesUsed: Int
    public var solvedProblems: Set<String>
    public var todaysEvents: [EarnRecord]
    public var earnedDays: Set<String>

    public init(balance: Double = 0,
                earnedToday: Double = 0,
                dayKey: String = "",
                monthKey: String = "",
                passesUsed: Int = 0,
                solvedProblems: Set<String> = [],
                todaysEvents: [EarnRecord] = [],
                earnedDays: Set<String> = []) {
        self.balance = balance
        self.earnedToday = earnedToday
        self.dayKey = dayKey
        self.monthKey = monthKey
        self.passesUsed = passesUsed
        self.solvedProblems = solvedProblems
        self.todaysEvents = todaysEvents
        self.earnedDays = earnedDays
    }
}

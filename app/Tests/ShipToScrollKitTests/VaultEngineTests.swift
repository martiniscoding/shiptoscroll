import XCTest
@testable import ShipToScrollKit

/// The rules in CLAUDE.md section 3, one test each. No clock, no files, no
/// macOS APIs: every one of these runs in microseconds.
final class VaultEngineTests: XCTestCase {

    /// 2026-03-10 at 09:00 UTC, a Tuesday morning: comfortably inside a day
    /// whichever boundary hour is in play.
    private func morning() -> TestClock {
        TestClock(Date(timeIntervalSince1970: 1_773_133_200))
    }

    private func engine(_ clock: TestClock,
                        _ configure: (inout EarnSettings) -> Void = { _ in }) -> VaultEngine {
        var settings = EarnSettings()
        configure(&settings)
        return VaultEngine(settings: settings, clock: clock)
    }

    // MARK: Filling

    func testStartsLockedAndEmpty() {
        let vault = engine(morning())
        XCTAssertTrue(vault.isLocked)
        XCTAssertEqual(vault.secondsLeft, 0)
    }

    func testPushAddsFifteenMinutes() {
        let vault = engine(morning())
        XCTAssertEqual(vault.credit(.push(repo: "invoice-app")), 15 * 60)
        XCTAssertEqual(vault.secondsLeft, 15 * 60)
        XCTAssertFalse(vault.isLocked)
    }

    func testOneTickIsWorthAQuarterOfAMinutePerFiveMinutes() {
        // 15 min per hour, five-minute ticks: 1.25 min a tick.
        let vault = engine(morning())
        XCTAssertEqual(vault.credit(.tick(source: "Cursor")), 75)
    }

    func testTwelveTicksMakeAnHourOfWorkWorthFifteenMinutes() {
        let vault = engine(morning())
        for _ in 0..<12 { vault.credit(.tick(source: "Cursor")) }
        XCTAssertEqual(vault.secondsLeft, 15 * 60)
    }

    func testSolveBonusCountsOnceEver() {
        let vault = engine(morning())
        XCTAssertEqual(vault.credit(.solve(problem: "leetcode:two-sum")), 15 * 60)
        XCTAssertEqual(vault.credit(.solve(problem: "leetcode:two-sum")), 0,
                       "the same problem must never pay twice")
        XCTAssertEqual(vault.secondsLeft, 15 * 60)
    }

    func testDifferentProblemsEachPay() {
        let vault = engine(morning())
        vault.credit(.solve(problem: "leetcode:two-sum"))
        vault.credit(.solve(problem: "codeforces:4A"))
        XCTAssertEqual(vault.secondsLeft, 30 * 60)
    }

    // MARK: The daily limit

    func testDailyLimitCapsEarnings() {
        let vault = engine(morning())            // 3 h limit
        for _ in 0..<20 { vault.credit(.push(repo: "r")) }   // would be 5 h
        XCTAssertEqual(vault.secondsLeft, 180 * 60)
    }

    func testDailyLimitGivesPartialCreditOnTheEventThatCrossesIt() {
        let vault = engine(morning()) { $0.dailyLimitMinutes = 20 }
        XCTAssertEqual(vault.credit(.push(repo: "r")), 15 * 60)
        // Only 5 minutes of room left, so the second push pays 5, not 15.
        XCTAssertEqual(vault.credit(.push(repo: "r")), 5 * 60)
        XCTAssertEqual(vault.credit(.push(repo: "r")), 0)
    }

    func testNoLimitMeansNoCap() {
        let vault = engine(morning()) { $0.dailyLimitMinutes = nil }
        for _ in 0..<20 { vault.credit(.push(repo: "r")) }
        XCTAssertEqual(vault.secondsLeft, 300 * 60)
    }

    func testGiftsIgnoreTheDailyLimit() {
        let vault = engine(morning()) { $0.dailyLimitMinutes = 15 }
        vault.credit(.push(repo: "r"))                 // fills the limit
        XCTAssertEqual(vault.credit(.push(repo: "r")), 0)
        // The welcome bonus and a pass still land.
        XCTAssertEqual(vault.credit(.welcome), 15 * 60)
        XCTAssertEqual(vault.credit(.emergencyPass), 15 * 60)
    }

    // MARK: Draining

    func testDrainingSpendsTheVault() {
        let vault = engine(morning())
        vault.credit(.push(repo: "r"))
        vault.drain(seconds: 60)
        XCTAssertEqual(vault.secondsLeft, 14 * 60)
    }

    func testDrainingStopsAtZeroAndLocks() {
        let vault = engine(morning())
        vault.credit(.push(repo: "r"))
        vault.drain(seconds: 99_999)
        XCTAssertEqual(vault.secondsLeft, 0)
        XCTAssertTrue(vault.isLocked)
    }

    func testLockNowGivesUpTheRemainder() {
        let vault = engine(morning())
        vault.credit(.push(repo: "r"))
        vault.lockNow()
        XCTAssertTrue(vault.isLocked)
    }

    func testLockStateChangeFiresOnBothEdges() {
        let vault = engine(morning())
        var changes: [Bool] = []
        vault.onLockStateChange = { changes.append($0) }

        vault.credit(.push(repo: "r"))      // unlocks
        vault.drain(seconds: 10)            // still unlocked, no event
        vault.drain(seconds: 99_999)        // locks
        XCTAssertEqual(changes, [false, true])
    }

    // MARK: The day

    func testDayRollsAtFourAMAndClearsTheVault() {
        let clock = morning()
        let vault = engine(clock)
        vault.credit(.push(repo: "r"))
        XCTAssertFalse(vault.isLocked)

        // 03:59 the next morning is still "today": nothing resets.
        clock.advance(hours: 18.9)
        vault.rollIfNeeded()
        XCTAssertFalse(vault.isLocked, "the day must not end before 4 AM")

        // Past 4 AM it is a new day and the vault is empty.
        clock.advance(hours: 0.2)
        vault.rollIfNeeded()
        XCTAssertTrue(vault.isLocked)
        XCTAssertEqual(vault.secondsLeft, 0)
    }

    func testNoCarryover() {
        let clock = morning()
        let vault = engine(clock)
        for _ in 0..<4 { vault.credit(.push(repo: "r")) }   // an hour banked
        clock.advance(days: 1)
        vault.rollIfNeeded()
        XCTAssertEqual(vault.secondsLeft, 0, "the vault clears to zero, nothing carries")
    }

    func testDailyLimitResetsWithTheDay() {
        let clock = morning()
        let vault = engine(clock) { $0.dailyLimitMinutes = 15 }
        vault.credit(.push(repo: "r"))
        XCTAssertEqual(vault.credit(.push(repo: "r")), 0)

        clock.advance(days: 1)
        XCTAssertEqual(vault.credit(.push(repo: "r")), 15 * 60, "a new day, a new allowance")
    }

    func testDayStartHourIsRespected() {
        // With a midnight boundary, 1 AM is already the next day.
        let clock = TestClock(Date(timeIntervalSince1970: 1_773_133_200))
        let vault = engine(clock) { $0.dayStartHour = 0 }
        vault.credit(.push(repo: "r"))
        clock.advance(hours: 16)        // 01:00 the next calendar day
        vault.rollIfNeeded()
        XCTAssertTrue(vault.isLocked)
    }

    // MARK: Emergency passes

    func testThreePassesPerMonth() {
        let vault = engine(morning())
        XCTAssertEqual(vault.passesLeft, 3)
        for _ in 0..<3 { XCTAssertGreaterThan(vault.credit(.emergencyPass), 0) }
        XCTAssertEqual(vault.passesLeft, 0)
        XCTAssertEqual(vault.credit(.emergencyPass), 0, "the fourth pass is refused")
    }

    func testPassesResetNextMonth() {
        let clock = morning()
        let vault = engine(clock)
        for _ in 0..<3 { vault.credit(.emergencyPass) }
        XCTAssertEqual(vault.passesLeft, 0)
        clock.advance(days: 31)
        vault.rollIfNeeded()
        XCTAssertEqual(vault.passesLeft, 3)
    }

    // MARK: Streaks and the day's story

    func testStreakCountsConsecutiveEarningDays() {
        let clock = morning()
        let vault = engine(clock)
        vault.credit(.push(repo: "r"))
        XCTAssertEqual(vault.streak, 1)

        clock.advance(days: 1); vault.credit(.push(repo: "r"))
        clock.advance(days: 1); vault.credit(.push(repo: "r"))
        XCTAssertEqual(vault.streak, 3)
    }

    func testStreakSurvivesADayThatHasNotEarnedYet() {
        let clock = morning()
        let vault = engine(clock)
        vault.credit(.push(repo: "r"))
        clock.advance(days: 1)
        vault.rollIfNeeded()
        XCTAssertEqual(vault.streak, 1, "yesterday's streak holds until today is missed")
    }

    func testStreakBreaksOnAMissedDay() {
        let clock = morning()
        let vault = engine(clock)
        vault.credit(.push(repo: "r"))
        clock.advance(days: 3)
        vault.rollIfNeeded()
        XCTAssertEqual(vault.streak, 0)
    }

    func testGiftsDoNotExtendAStreak() {
        let vault = engine(morning())
        vault.credit(.welcome)
        XCTAssertEqual(vault.streak, 0, "a welcome bonus is not a day's work")
    }

    func testBreakdownSplitsTimeFromPushesFromSolves() {
        let vault = engine(morning())
        vault.credit(.push(repo: "invoice-app"))
        vault.credit(.solve(problem: "leetcode:two-sum"))
        for _ in 0..<4 { vault.credit(.tick(source: "Cursor")) }   // 5 min
        let parts = vault.todaysBreakdown
        XCTAssertEqual(parts.pushes, 15 * 60)
        XCTAssertEqual(parts.solves, 15 * 60)
        XCTAssertEqual(parts.time, 5 * 60)
    }

    func testTodaysEventsClearWithTheDay() {
        let clock = morning()
        let vault = engine(clock)
        vault.credit(.push(repo: "r"))
        XCTAssertEqual(vault.todaysEvents.count, 1)
        clock.advance(days: 1)
        vault.rollIfNeeded()
        XCTAssertTrue(vault.todaysEvents.isEmpty)
    }

    // MARK: Persistence

    func testSnapshotRoundTrips() {
        let clock = morning()
        let vault = engine(clock)
        vault.credit(.push(repo: "invoice-app"))
        vault.credit(.solve(problem: "leetcode:two-sum"))
        vault.credit(.emergencyPass)

        let restored = VaultEngine(settings: EarnSettings(), clock: clock, snapshot: vault.snapshot)
        XCTAssertEqual(restored.secondsLeft, vault.secondsLeft)
        XCTAssertEqual(restored.passesLeft, vault.passesLeft)
        XCTAssertEqual(restored.credit(.solve(problem: "leetcode:two-sum")), 0,
                       "a solved problem stays solved across a relaunch")
    }

    func testSnapshotSurvivesJSON() throws {
        let vault = engine(morning())
        vault.credit(.push(repo: "r"))
        let data = try JSONEncoder().encode(vault.snapshot)
        let back = try JSONDecoder().decode(VaultSnapshot.self, from: data)
        XCTAssertEqual(back, vault.snapshot)
    }

    func testRelaunchOnANewDayStartsEmpty() {
        let clock = morning()
        let vault = engine(clock)
        vault.credit(.push(repo: "r"))
        let saved = vault.snapshot

        clock.advance(days: 1)
        let restored = VaultEngine(settings: EarnSettings(), clock: clock, snapshot: saved)
        XCTAssertEqual(restored.secondsLeft, 0, "yesterday's vault does not come back")
    }

    // MARK: Debug durations

    func testDebugSettingsShortenEverything() {
        let vault = engine(morning()) { $0 = .debugFast }
        XCTAssertEqual(vault.credit(.push(repo: "r")), 60)
        XCTAssertEqual(vault.credit(.tick(source: "Cursor")), 10)
    }
}

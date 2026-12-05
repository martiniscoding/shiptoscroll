import XCTest
@testable import ShipToScrollKit

/// The dashboard must only show what we recorded, and must agree with the
/// vault about where a day begins (CLAUDE.md sections 3.2 and 5.3).
final class DashboardDataTests: XCTestCase {

    private var url: URL!

    override func setUp() {
        super.setUp()
        url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("sts-dash-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: url)
        super.tearDown()
    }

    private func store(_ build: (inout AppState) -> Void) -> Store {
        let store = Store(url: url)
        store.update(build)
        return store
    }

    func testEmptyHistoryGivesZerosNotGuesses() {
        let stats = DashboardStats.from(store: Store(url: url), range: .week)
        XCTAssertEqual(stats.builtSeconds, 0)
        XCTAssertEqual(stats.scrolledSeconds, 0)
        XCTAssertEqual(stats.pushes, 0)
        XCTAssertEqual(stats.streakDays, 0)
        XCTAssertTrue(stats.built.isEmpty)
        XCTAssertTrue(stats.scrolled.isEmpty)
        XCTAssertNil(stats.builtDelta, "no previous week means no comparison to draw")
    }

    func testCountsBuiltAndScrolledInRange() {
        let now = Date()
        let s = store { state in
            state.history = [
                EarnRecord(at: now, label: "Pushed to invoice-app", seconds: 900, isEarned: true),
                EarnRecord(at: now, label: "Cursor", seconds: 600, isEarned: true),
            ]
            state.scrollHistory = [
                EarnRecord(at: now, label: "X", seconds: 300, isEarned: false),
            ]
        }
        let stats = DashboardStats.from(store: s, range: .week, now: now)
        XCTAssertEqual(stats.builtSeconds, 1500)
        XCTAssertEqual(stats.scrolledSeconds, 300)
        XCTAssertEqual(stats.pushes, 1)
        XCTAssertEqual(stats.shipRatio, 5.0, "1500 built against 300 scrolled is 5x")
    }

    func testIgnoresRecordsOutsideTheRange() {
        let now = Date()
        let s = store { state in
            state.history = [
                EarnRecord(at: now, label: "Cursor", seconds: 600, isEarned: true),
                EarnRecord(at: now.addingTimeInterval(-40 * 86_400),
                           label: "Cursor", seconds: 9_999, isEarned: true),
            ]
        }
        XCTAssertEqual(DashboardStats.from(store: s, range: .week, now: now).builtSeconds, 600)
        XCTAssertEqual(DashboardStats.from(store: s, range: .month, now: now).builtSeconds, 600,
                       "40 days back is outside a 30-day month view too")
    }

    func testGroupsSourcesBiggestFirst() {
        let now = Date()
        let s = store { state in
            state.history = [
                EarnRecord(at: now, label: "Cursor", seconds: 300, isEarned: true),
                EarnRecord(at: now, label: "Xcode", seconds: 900, isEarned: true),
                EarnRecord(at: now, label: "Cursor", seconds: 300, isEarned: true),
            ]
        }
        let built = DashboardStats.from(store: s, range: .week, now: now).built
        XCTAssertEqual(built.map(\.name), ["Xcode", "Cursor"])
        XCTAssertEqual(built.map(\.seconds), [900, 600], "the same source is added up")
    }

    func testTodayUsesTheVaultsDayBoundaryNotMidnight() {
        // 2 AM. With a 4 AM day start that still belongs to yesterday, so an
        // event from 11 PM last night must count as "today".
        var components = DateComponents()
        components.year = 2026; components.month = 3; components.day = 5; components.hour = 2
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let twoAM = calendar.date(from: components)!
        let lastEvening = twoAM.addingTimeInterval(-3 * 3600)   // 11 PM

        let s = store { state in
            state.settings.dayStartHour = 4
            state.history = [EarnRecord(at: lastEvening, label: "Cursor",
                                        seconds: 600, isEarned: true)]
        }
        let stats = DashboardStats.from(store: s, range: .today, now: twoAM)
        XCTAssertEqual(stats.builtSeconds, 600,
                       "late-night coding counts for the day the user thinks it is")
    }

    func testChartHasOneBarPerDayOfTheWeek() {
        let stats = DashboardStats.from(store: Store(url: url), range: .week)
        XCTAssertEqual(stats.days.count, 7)
    }

    func testPassesAreCountedAsMehs() {
        let now = Date()
        let s = store { state in
            state.history = [
                EarnRecord(at: now, label: "Emergency pass", seconds: 900, isEarned: false),
            ]
        }
        XCTAssertEqual(DashboardStats.from(store: s, range: .week, now: now).mehCount, 1)
    }
}

import XCTest
@testable import ShipToScrollKit

/// The 4 AM day boundary (CLAUDE.md section 3.2).
final class DayBoundaryTests: XCTestCase {

    private let utc = TimeZone(identifier: "UTC")!

    private func date(_ iso: String) -> Date {
        let f = ISO8601DateFormatter()
        f.timeZone = utc
        return f.date(from: iso)!
    }

    func testLateNightCodingBelongsToTheDayBefore() {
        let b = DayBoundary(startHour: 4)
        // 2 AM on the 5th is still the 4th's day.
        XCTAssertEqual(b.dayKey(for: date("2026-03-05T02:00:00Z"), in: utc), "2026-03-04")
        // 5 AM on the 5th has rolled over.
        XCTAssertEqual(b.dayKey(for: date("2026-03-05T05:00:00Z"), in: utc), "2026-03-05")
    }

    func testBoundaryIsExactlyAtTheStartHour() {
        let b = DayBoundary(startHour: 4)
        XCTAssertEqual(b.dayKey(for: date("2026-03-05T03:59:59Z"), in: utc), "2026-03-04")
        XCTAssertEqual(b.dayKey(for: date("2026-03-05T04:00:00Z"), in: utc), "2026-03-05")
    }

    func testMidnightStartBehavesLikeACalendarDay() {
        let b = DayBoundary(startHour: 0)
        XCTAssertEqual(b.dayKey(for: date("2026-03-05T02:00:00Z"), in: utc), "2026-03-05")
    }

    func testOutOfRangeHoursAreClamped() {
        XCTAssertEqual(DayBoundary(startHour: 99).startHour, 23)
        XCTAssertEqual(DayBoundary(startHour: -5).startHour, 0)
    }

    func testMonthKeyFollowsTheSameShiftedClock() {
        let b = DayBoundary(startHour: 4)
        // 2 AM on the 1st still belongs to the month that is ending.
        XCTAssertEqual(b.monthKey(for: date("2026-04-01T02:00:00Z"), in: utc), "2026-03")
        XCTAssertEqual(b.monthKey(for: date("2026-04-01T06:00:00Z"), in: utc), "2026-04")
    }

    func testFollowsTheLocalTimeZone() {
        let b = DayBoundary(startHour: 4)
        let india = TimeZone(identifier: "Asia/Kolkata")!
        // 23:00 UTC is 04:30 the next day in India: a new day there, not here.
        let instant = date("2026-03-04T23:00:00Z")
        XCTAssertEqual(b.dayKey(for: instant, in: utc), "2026-03-04")
        XCTAssertEqual(b.dayKey(for: instant, in: india), "2026-03-05")
    }
}

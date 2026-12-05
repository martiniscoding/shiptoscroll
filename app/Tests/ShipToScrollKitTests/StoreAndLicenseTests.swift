import XCTest
@testable import ShipToScrollKit

/// Persistence and the trial clock.
final class StoreAndLicenseTests: XCTestCase {

    private var url: URL!

    override func setUp() {
        super.setUp()
        url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("sts-store-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: url)
        super.tearDown()
    }

    // MARK: Store

    func testRecordsFirstLaunchOnce() {
        let first = Store(url: url)
        let stamp = first.state.firstLaunch
        XCTAssertNotNil(stamp)

        let second = Store(url: url)
        XCTAssertEqual(second.state.firstLaunch, stamp,
                       "the trial clock must not restart on every launch")
    }

    func testStateSurvivesAReload() {
        let store = Store(url: url)
        store.update { state in
            state.productive.add(.app(bundleID: "com.microsoft.VSCode", name: "VS Code"))
            state.distractions.add(.site(domain: "x.com", pathPrefix: nil, name: "X"))
            state.repoPaths = ["/tmp/a"]
            state.hasFinishedOnboarding = true
        }
        store.saveNow()

        let reloaded = Store(url: url)
        XCTAssertTrue(reloaded.state.hasFinishedOnboarding)
        XCTAssertEqual(reloaded.state.repoPaths, ["/tmp/a"])
        XCTAssertNotNil(reloaded.state.productive.match(bundleID: "com.microsoft.VSCode"))
        XCTAssertNotNil(reloaded.state.distractions.match(url: "https://x.com/home"))
    }

    func testHistoryIsTrimmedToNinetyDays() {
        let store = Store(url: url)
        store.update { state in
            state.history = [
                EarnRecord(at: Date().addingTimeInterval(-100 * 86_400),
                           label: "old", seconds: 60, isEarned: true)
            ]
        }
        store.record(EarnRecord(at: Date(), label: "new", seconds: 60, isEarned: true))
        XCTAssertEqual(store.state.history.map(\.label), ["new"],
                       "anything past 90 days goes (CLAUDE.md section 7)")
    }

    func testDeleteHistoryEmptiesIt() {
        let store = Store(url: url)
        store.record(EarnRecord(at: Date(), label: "x", seconds: 60, isEarned: true))
        store.deleteHistory()
        XCTAssertTrue(store.state.history.isEmpty)
    }

    func testExportIsReadableJSON() throws {
        let store = Store(url: url)
        store.record(EarnRecord(at: Date(), label: "Pushed to app", seconds: 900, isEarned: true))
        let data = try XCTUnwrap(store.exportHistory())
        let text = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(text.contains("Pushed to app"))
    }

    func testAMissingFileGivesCleanDefaults() {
        let store = Store(url: url.appendingPathExtension("nope"))
        XCTAssertFalse(store.state.hasFinishedOnboarding)
        XCTAssertTrue(store.state.productive.isEmpty)
        XCTAssertEqual(store.state.settings.minutesPerPush, 15)
    }

    func testACorruptFileGivesCleanDefaultsRatherThanCrashing() throws {
        try "{ not json".write(to: url, atomically: true, encoding: .utf8)
        let store = Store(url: url)
        XCTAssertFalse(store.state.hasFinishedOnboarding)
    }

    // MARK: Trial

    @MainActor
    func testTrialCountsDownFromSevenDays() {
        let store = Store(url: url)
        store.update { $0.firstLaunch = Date() }
        let license = LicenseManager(store: store)
        XCTAssertEqual(license.status, .trial(daysLeft: 7))
        XCTAssertTrue(license.status.allowsUse)
    }

    @MainActor
    func testTrialExpiresAfterSevenDays() {
        let store = Store(url: url)
        store.update { $0.firstLaunch = Date().addingTimeInterval(-8 * 86_400) }
        let license = LicenseManager(store: store)
        XCTAssertEqual(license.status, .expired)
        XCTAssertFalse(license.status.allowsUse)
    }

    @MainActor
    func testLastDayOfTrialStillWorks() {
        let store = Store(url: url)
        // Six and a half days in: one day left, still usable.
        store.update { $0.firstLaunch = Date().addingTimeInterval(-6.5 * 86_400) }
        let license = LicenseManager(store: store)
        XCTAssertTrue(license.status.allowsUse)
    }
}

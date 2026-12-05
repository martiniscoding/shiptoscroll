import XCTest
@testable import ShipToScrollKit

/// Earning time by having something productive open — the main way the vault
/// fills (CLAUDE.md section 3.1, source 2). Pushes and solves are bonuses on
/// top of this, not a replacement for it.
@MainActor
final class EarningTimeTests: XCTestCase {

    /// The productive list a developer gets out of the box: the coding apps
    /// found on the Mac, plus the problem pages.
    private func defaultProductiveList() -> RuleList {
        var list = RuleList()
        list.add(.app(bundleID: "com.microsoft.VSCode", name: "Visual Studio Code"))
        list.add(.app(bundleID: "com.apple.dt.Xcode", name: "Xcode"))
        list.add(.app(bundleID: "com.apple.Terminal", name: "Terminal"))
        for page in InstalledApps.problemPages { list.add(page) }
        return list
    }

    private func tracker(frontmost: String?, tab: String? = nil) -> ActivityTracker {
        ActivityTracker(browsers: BrowserMonitor(),
                        presence: Presence(),
                        productive: { self.defaultProductiveList() },
                        tickSeconds: { 300 },
                        frontmostBundleID: { frontmost },
                        activeTabURL: { _ in tab })
    }

    // MARK: Apps earn

    func testVSCodeOpenAndFrontmostEarns() {
        XCTAssertEqual(tracker(frontmost: "com.microsoft.VSCode").productiveSourceNow(),
                       "Visual Studio Code")
    }

    func testXcodeEarns() {
        XCTAssertEqual(tracker(frontmost: "com.apple.dt.Xcode").productiveSourceNow(), "Xcode")
    }

    func testTerminalEarns() {
        XCTAssertEqual(tracker(frontmost: "com.apple.Terminal").productiveSourceNow(), "Terminal")
    }

    func testSomethingNotOnTheListEarnsNothing() {
        XCTAssertNil(tracker(frontmost: "com.apple.MobileSMS").productiveSourceNow())
    }

    // MARK: Websites earn

    func testLeetCodeProblemPageEarns() {
        let t = tracker(frontmost: "com.google.Chrome",
                        tab: "https://leetcode.com/problems/two-sum/")
        XCTAssertEqual(t.productiveSourceNow(), "LeetCode")
    }

    func testCodeforcesProblemEarns() {
        let t = tracker(frontmost: "com.apple.Safari",
                        tab: "https://codeforces.com/problemset/problem/4/A")
        XCTAssertEqual(t.productiveSourceNow(), "Codeforces")
    }

    func testHackerRankChallengeEarns() {
        let t = tracker(frontmost: "com.brave.Browser",
                        tab: "https://www.hackerrank.com/challenges/solve-me-first/problem")
        XCTAssertEqual(t.productiveSourceNow(), "HackerRank")
    }

    func testLeetCodeDiscussionFeedEarnsNothing() {
        let t = tracker(frontmost: "com.google.Chrome",
                        tab: "https://leetcode.com/discuss/interview-question")
        XCTAssertNil(t.productiveSourceNow(), "only problem pages count")
    }

    func testScrollingXInTheBrowserEarnsNothing() {
        let t = tracker(frontmost: "com.google.Chrome", tab: "https://x.com/home")
        XCTAssertNil(t.productiveSourceNow())
    }

    // MARK: The tick credits the vault

    func testAnHourInVSCodeFillsFifteenMinutes() {
        let clock = TestClock(Date(timeIntervalSince1970: 1_773_133_200))
        let vault = VaultEngine(settings: EarnSettings(), clock: clock)
        let t = tracker(frontmost: "com.microsoft.VSCode")
        t.onEarn = { source in vault.credit(.tick(source: source)) }

        // Twelve five-minute ticks is one hour of having it open and frontmost.
        for _ in 0..<12 { t.tick() }

        XCTAssertEqual(vault.secondsLeft, 15 * 60,
                       "an hour of coding is worth 15 minutes of scrolling")
        XCTAssertFalse(vault.isLocked, "no push needed: time alone unlocks")
    }

    func testAnHourOnLeetCodeFillsFifteenMinutes() {
        let clock = TestClock(Date(timeIntervalSince1970: 1_773_133_200))
        let vault = VaultEngine(settings: EarnSettings(), clock: clock)
        let t = tracker(frontmost: "com.google.Chrome",
                        tab: "https://leetcode.com/problems/two-sum/")
        t.onEarn = { source in vault.credit(.tick(source: source)) }

        for _ in 0..<12 { t.tick() }

        XCTAssertEqual(vault.secondsLeft, 15 * 60)
        XCTAssertFalse(vault.isLocked, "no solve needed: time on the page alone unlocks")
    }

    func testTimeAndPushesAndSolvesAllAddUp() {
        let clock = TestClock(Date(timeIntervalSince1970: 1_773_133_200))
        let vault = VaultEngine(settings: EarnSettings(), clock: clock)
        let t = tracker(frontmost: "com.microsoft.VSCode")
        t.onEarn = { source in vault.credit(.tick(source: source)) }

        for _ in 0..<12 { t.tick() }                       // +15 from an hour's coding
        vault.credit(.push(repo: "invoice-app"))           // +15 bonus
        vault.credit(.solve(problem: "leetcode:two-sum"))  // +15 bonus

        XCTAssertEqual(vault.secondsLeft, 45 * 60)
        let parts = vault.todaysBreakdown
        XCTAssertEqual(parts.time, 15 * 60)
        XCTAssertEqual(parts.pushes, 15 * 60)
        XCTAssertEqual(parts.solves, 15 * 60)
    }

    func testNothingProductiveMeansNoCredit() {
        let clock = TestClock(Date(timeIntervalSince1970: 1_773_133_200))
        let vault = VaultEngine(settings: EarnSettings(), clock: clock)
        let t = tracker(frontmost: "com.apple.MobileSMS")
        t.onEarn = { source in vault.credit(.tick(source: source)) }

        for _ in 0..<12 { t.tick() }
        XCTAssertEqual(vault.secondsLeft, 0)
    }
}

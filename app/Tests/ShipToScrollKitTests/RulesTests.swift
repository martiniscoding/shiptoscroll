import XCTest
@testable import ShipToScrollKit

/// The matcher behind both lists (CLAUDE.md section 3). Domain rules match
/// subdomains; path rules narrow them.
final class RulesTests: XCTestCase {

    private func list(_ targets: Target...) -> RuleList { RuleList(targets: targets) }

    // MARK: Apps

    func testMatchesAppByBundleID() {
        let l = list(.app(bundleID: "com.microsoft.VSCode", name: "VS Code"))
        XCTAssertNotNil(l.match(bundleID: "com.microsoft.VSCode"))
        XCTAssertNotNil(l.match(bundleID: "com.microsoft.vscode"), "case must not matter")
        XCTAssertNil(l.match(bundleID: "com.apple.Safari"))
        XCTAssertNil(l.match(bundleID: nil))
    }

    // MARK: Domains

    func testMatchesDomainAndSubdomains() {
        let l = list(.site(domain: "youtube.com", pathPrefix: nil, name: "YouTube"))
        XCTAssertNotNil(l.match(url: "https://youtube.com/feed"))
        XCTAssertNotNil(l.match(url: "https://www.youtube.com/watch?v=abc"))
        XCTAssertNotNil(l.match(url: "https://m.youtube.com/"))
    }

    func testDoesNotMatchALookalikeDomain() {
        let l = list(.site(domain: "x.com", pathPrefix: nil, name: "X"))
        XCTAssertNil(l.match(url: "https://notx.com/"), "only whole labels may match")
        XCTAssertNil(l.match(url: "https://x.community.org/"))
    }

    func testIgnoresPortAndCredentialsAndQuery() {
        let l = list(.site(domain: "x.com", pathPrefix: nil, name: "X"))
        XCTAssertNotNil(l.match(url: "https://x.com:443/home?foo=1#bar"))
        XCTAssertNotNil(l.match(url: "https://user@x.com/home"))
    }

    func testOnlyHTTPAndHTTPSCanMatch() {
        let l = list(.site(domain: "newtab", pathPrefix: nil, name: "New tab"))
        XCTAssertNil(l.match(url: "chrome://newtab"))
        XCTAssertNil(l.match(url: "about:blank"))
        XCTAssertNil(l.match(url: "file:///Users/x/index.html"))
        XCTAssertNil(l.match(url: ""))
    }

    // MARK: Path rules

    func testPathPrefixNarrowsADomain() {
        let l = list(.site(domain: "leetcode.com", pathPrefix: "/problems", name: "LeetCode"))
        XCTAssertNotNil(l.match(url: "https://leetcode.com/problems/two-sum/"))
        XCTAssertNil(l.match(url: "https://leetcode.com/discuss/interview"),
                     "the discussion feed must not earn")
        XCTAssertNil(l.match(url: "https://leetcode.com/contest/"))
    }

    func testShortsRuleMatchesOnlyShorts() {
        let l = list(.site(domain: "youtube.com", pathPrefix: "/shorts", name: "Shorts"))
        XCTAssertNotNil(l.match(url: "https://www.youtube.com/shorts/abc123"))
        XCTAssertNil(l.match(url: "https://www.youtube.com/watch?v=abc"))
    }

    // MARK: Parsing what the user types

    func testParsesPlainDomain() {
        guard case .site(let domain, let path, let name)? = Target.site(fromUserInput: "x.com") else {
            return XCTFail("should parse")
        }
        XCTAssertEqual(domain, "x.com")
        XCTAssertNil(path)
        XCTAssertEqual(name, "X")
    }

    func testParsesFullURLAndStripsWWW() {
        guard case .site(let domain, _, _)? = Target.site(fromUserInput: "https://www.YouTube.com/") else {
            return XCTFail("should parse")
        }
        XCTAssertEqual(domain, "youtube.com")
    }

    func testParsesAPathRule() {
        guard case .site(let domain, let path, _)? = Target.site(fromUserInput: "youtube.com/shorts") else {
            return XCTFail("should parse")
        }
        XCTAssertEqual(domain, "youtube.com")
        XCTAssertEqual(path, "/shorts")
    }

    func testRejectsNonsense() {
        XCTAssertNil(Target.site(fromUserInput: ""))
        XCTAssertNil(Target.site(fromUserInput: "   "))
        XCTAssertNil(Target.site(fromUserInput: "not a domain"))
        XCTAssertNil(Target.site(fromUserInput: "localhost"))
    }

    // MARK: List housekeeping

    func testAddIsIdempotentAndRemoveWorks() {
        var l = RuleList()
        let x = Target.site(domain: "x.com", pathPrefix: nil, name: "X")
        l.add(x); l.add(x)
        XCTAssertEqual(l.targets.count, 1)
        l.remove(x)
        XCTAssertTrue(l.isEmpty)
    }

    func testRoundTripsThroughJSON() throws {
        let l = list(.app(bundleID: "com.microsoft.VSCode", name: "VS Code"),
                     .site(domain: "leetcode.com", pathPrefix: "/problems", name: "LeetCode"))
        let data = try JSONEncoder().encode(l)
        XCTAssertEqual(try JSONDecoder().decode(RuleList.self, from: data), l)
    }
}

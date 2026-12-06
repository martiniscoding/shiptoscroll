import SwiftUI

/// Everything the seven onboarding steps collect, in one observable object.
///
/// This step of the build is the screens only, so the lists below are the
/// sample data from the designs. The next step replaces the three "found on
/// this Mac" lists with real scans (git repos under the code folder, installed
/// coding apps, installed browsers) without any of the views changing: they
/// only ever read `model.repos`, `model.codingApps` and `model.browsers`.
@MainActor
final class OnboardingModel: ObservableObject {

    // MARK: Navigation

    static let totalSteps = 7

    @Published var step = 1

    var canGoBack: Bool { step > 1 }

    func next() {
        guard step < Self.totalSteps else { return }
        withAnimation(.easeOut(duration: 0.14)) { step += 1 }
    }

    func back() {
        guard step > 1 else { return }
        withAnimation(.easeOut(duration: 0.14)) { step -= 1 }
    }

    // MARK: Step 2, what to lock

    /// One tickable thing, used for sites, apps, repos and coding apps alike.
    struct Choice: Identifiable, Hashable {
        let id = UUID()
        var name: String
        var isOn: Bool
        /// The mark shown beside the name. Repos have none: they are the
        /// user's own folders, not a brand.
        var logo: Logo? = nil
        /// What this choice means to the engine: an app bundle ID or a site
        /// domain. Repos carry none; they are handled by path instead.
        var target: Target? = nil
        /// For repos: the folder on disk.
        var path: String? = nil
    }

    @Published var websites: [Choice] = [
        site("X", "x.com", on: true),
        site("YouTube", "youtube.com", on: true),
        site("Instagram", "instagram.com", on: true),
        site("Reddit", "reddit.com", on: true),
        site("LinkedIn", "linkedin.com", on: false),
        site("Facebook", "facebook.com", on: false),
        site("Netflix", "netflix.com", on: false),
        site("Twitch", "twitch.tv", on: false),
        site("Hacker News", "news.ycombinator.com", on: false),
    ]

    /// Builds one site row with the domain the engine will actually match.
    /// The mark comes from `BrandMark.forSite`, the same table Settings
    /// reads, so the two screens can never show a site differently.
    static func site(_ name: String, _ domain: String, on: Bool) -> Choice {
        Choice(name: name, isOn: on,
               logo: BrandMark.forSite(domain: domain).map(Logo.mark),
               target: .site(domain: domain, pathPrefix: nil, name: name))
    }

    /// What the user types into "Add a site" before pressing Add.
    @Published var newSite = ""

    @Published var blockedApps: [Choice] = [
        .init(name: "X app", isOn: true,
              logo: .app("maccatalyst.com.atebits.Tweetie2", fallback: .x),
              target: .app(bundleID: "maccatalyst.com.atebits.Tweetie2", name: "X app")),
        .init(name: "Discord", isOn: false,
              logo: .app("com.hnc.Discord", fallback: .discord),
              target: .app(bundleID: "com.hnc.Discord", name: "Discord")),
    ]

    /// Adds a typed domain to the list, already ticked. Trims whitespace and
    /// ignores an empty box or a domain that is already there.
    func addSite() {
        let name = newSite.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        guard !websites.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else {
            newSite = ""
            return
        }
        guard let target = Target.site(fromUserInput: name) else { return }
        // A typed site gets a mark too when we happen to have drawn one;
        // anything else shows the plain globe.
        var logo: Logo?
        if case .site(let domain, _, _) = target {
            logo = BrandMark.forSite(domain: domain).map(Logo.mark)
        }
        websites.append(.init(name: target.name, isOn: true, logo: logo, target: target))
        newSite = ""
    }

    // MARK: Step 3, how you earn

    @Published var codeFolder = "~/code"

    @Published var repos: [Choice] = [
        .init(name: "invoice-app", isOn: true),
        .init(name: "portfolio", isOn: true),
        .init(name: "api-server", isOn: true),
    ]

    /// Bundle IDs verified against a real Mac; the drawn mark is only used
    /// when that app is not installed.
    @Published var codingApps: [Choice] = [
        .init(name: "VS Code", isOn: true,
              logo: .app("com.microsoft.VSCode", fallback: .vscode)),
        .init(name: "Cursor", isOn: true,
              logo: .app("com.todesktop.230313mzl4w4u92", fallback: .cursor)),
        .init(name: "Xcode", isOn: true,
              logo: .app("com.apple.dt.Xcode", fallback: .xcode)),
        .init(name: "Terminal", isOn: true,
              logo: .app("com.apple.Terminal", fallback: .terminal)),
        .init(name: "Warp", isOn: true,
              logo: .app("dev.warp.Warp-Stable", "dev.warp.Warp", fallback: .warp)),
    ]

    // MARK: Step 4, problem solving

    @Published var countProblemTime = true
    @Published var leetCodeUsername = ""
    @Published var codeforcesHandle = ""

    /// What the Connect button is doing, per service. The profile is checked
    /// before it is saved (CLAUDE.md 4.4), so a typo is caught here rather
    /// than silently never paying a bonus.
    enum ConnectState: Equatable {
        case idle
        case checking
        case connected
        case notFound
        case unreachable

        /// Shown in place of the button once it has been pressed.
        var message: String? {
            switch self {
            case .idle, .checking: return nil
            case .connected:       return "Connected"
            case .notFound:        return "No profile with that name."
            case .unreachable:     return "Could not reach the site. Try again later."
            }
        }

        var isGood: Bool { self == .connected }
    }

    @Published var leetCodeState: ConnectState = .idle
    @Published var codeforcesState: ConnectState = .idle

    // MARK: Step 5, your rules

    @Published var minutesPerPush = 15
    @Published var minutesPerCodingHour = 15

    /// Daily earning cap. `nil` minutes means no limit (CLAUDE.md 3.1).
    enum DailyLimit: Hashable, CaseIterable {
        case twoHours, threeHours, fourHours, none

        var label: String {
            switch self {
            case .twoHours: return "2 hours"
            case .threeHours: return "3 hours"
            case .fourHours: return "4 hours"
            case .none: return "No limit"
            }
        }
    }

    @Published var dailyLimit: DailyLimit = .threeHours

    /// Hour of the day the vault refreshes, 0...23. Default 4 AM.
    @Published var dayStartHour = 4

    // MARK: Step 6, permissions

    /// A supported browser we need Automation permission for.
    struct Browser: Identifiable, Hashable {
        let id = UUID()
        var name: String
        var allowed: Bool
        var logo: Logo
    }

    @Published var browsers: [Browser] = [
        .init(name: "Safari", allowed: true,
              logo: .app("com.apple.Safari", fallback: .safari)),
        .init(name: "Google Chrome", allowed: false,
              logo: .app("com.google.Chrome", fallback: .chrome)),
        .init(name: "Arc", allowed: false,
              logo: .app("company.thebrowser.Browser", fallback: .arc)),
    ]

    @Published var notificationsAllowed = false
    @Published var openAtLogin = true

    /// Stand-in for the real Apple Events / notification prompts, which land
    /// in the permissions step of the next build.
    func allowBrowser(_ browser: Browser) {
        guard let index = browsers.firstIndex(of: browser) else { return }
        browsers[index].allowed = true
    }

    // MARK: Step 7, ready

    /// The welcome bonus, in seconds, shown as 15:00 on the last screen.
    let welcomeBonusSeconds = 15 * 60

    var welcomeBonusText: String {
        String(format: "%d:%02d", welcomeBonusSeconds / 60, welcomeBonusSeconds % 60)
    }

    // The last screen reads back what was chosen, so nothing is a surprise
    // once the window closes.

    /// "X, YouTube, Instagram, Reddit and the X app"
    var lockedSummary: String {
        let names = websites.filter(\.isOn).map(\.name) + blockedApps.filter(\.isOn).map(\.name)
        return Self.sentence(names, ifEmpty: "Nothing yet")
    }

    /// "3 repos, 5 coding apps and LeetCode"
    var earningSummary: String {
        var parts: [String] = []
        let repoCount = repos.filter(\.isOn).count
        if repoCount > 0 { parts.append("\(repoCount) repo\(repoCount == 1 ? "" : "s")") }
        let appCount = codingApps.filter(\.isOn).count
        if appCount > 0 { parts.append("\(appCount) coding app\(appCount == 1 ? "" : "s")") }
        if countProblemTime { parts.append("problem pages") }
        if !leetCodeUsername.isEmpty { parts.append("LeetCode") }
        if !codeforcesHandle.isEmpty { parts.append("Codeforces") }
        return Self.sentence(parts, ifEmpty: "Nothing yet")
    }

    /// "+15 min per push, +15 min per coding hour, day starts at 4:00 AM"
    var rulesSummary: String {
        let hour = dayStartHour % 12 == 0 ? 12 : dayStartHour % 12
        let suffix = dayStartHour < 12 ? "AM" : "PM"
        return "+\(minutesPerPush) min per push, +\(minutesPerCodingHour) min per coding hour, day starts at \(hour):00 \(suffix)"
    }

    /// Joins names the way a person would: "a, b and c".
    private static func sentence(_ items: [String], ifEmpty fallback: String) -> String {
        switch items.count {
        case 0: return fallback
        case 1: return items[0]
        default: return items.dropLast().joined(separator: ", ") + " and " + items[items.count - 1]
        }
    }
}

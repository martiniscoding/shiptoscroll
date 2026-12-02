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
    }

    @Published var websites: [Choice] = [
        .init(name: "X", isOn: true),
        .init(name: "YouTube", isOn: true),
        .init(name: "Instagram", isOn: true),
        .init(name: "Reddit", isOn: true),
        .init(name: "LinkedIn", isOn: false),
        .init(name: "Facebook", isOn: false),
        .init(name: "Netflix", isOn: false),
        .init(name: "Twitch", isOn: false),
        .init(name: "Hacker News", isOn: false),
    ]

    /// What the user types into "Add a site" before pressing Add.
    @Published var newSite = ""

    @Published var blockedApps: [Choice] = [
        .init(name: "X app", isOn: true),
        .init(name: "Discord", isOn: false),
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
        websites.append(.init(name: name, isOn: true))
        newSite = ""
    }

    // MARK: Step 3, how you earn

    @Published var codeFolder = "~/code"

    @Published var repos: [Choice] = [
        .init(name: "invoice-app", isOn: true),
        .init(name: "portfolio", isOn: true),
        .init(name: "api-server", isOn: true),
    ]

    @Published var codingApps: [Choice] = [
        .init(name: "VS Code", isOn: true),
        .init(name: "Cursor", isOn: true),
        .init(name: "Xcode", isOn: true),
        .init(name: "Terminal", isOn: true),
        .init(name: "Warp", isOn: true),
    ]

    // MARK: Step 4, problem solving

    @Published var countProblemTime = true
    @Published var leetCodeUsername = ""
    @Published var codeforcesHandle = ""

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

    enum Carryover: Hashable, CaseIterable {
        case none, thirtyMinutes, oneHour

        var label: String {
            switch self {
            case .none: return "Nothing"
            case .thirtyMinutes: return "Up to 30 min"
            case .oneHour: return "Up to 1 hour"
            }
        }
    }

    @Published var carryover: Carryover = .thirtyMinutes

    // MARK: Step 6, permissions

    /// A supported browser we need Automation permission for.
    struct Browser: Identifiable, Hashable {
        let id = UUID()
        var name: String
        var allowed: Bool
    }

    @Published var browsers: [Browser] = [
        .init(name: "Safari", allowed: true),
        .init(name: "Google Chrome", allowed: false),
        .init(name: "Arc", allowed: false),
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
}

import Foundation

/// Everything that can put time into the vault.
///
/// There are two mechanisms behind these cases and it is worth keeping them
/// straight (CLAUDE.md section 3.1):
///
/// - `tick` is *time*: the five-minute timer found something productive
///   frontmost and credits a slice.
/// - `push` and `solve` are *events*: something discrete happened and earns
///   a bonus on top.
/// - `welcome` and `emergencyPass` are neither; they are gifts, and they
///   deliberately skip the daily limit.
public enum VaultEvent: Equatable, Sendable {

    /// A `git push` landed in a watched repo. The repo name is carried so the
    /// notification can say "Pushed to invoice-app" (CLAUDE.md section 5.3).
    case push(repo: String)

    /// One five-minute tick during which something productive was frontmost.
    /// What was frontmost is carried for the dashboard's "where you built".
    case tick(source: String)

    /// A newly solved problem. The id is `site:slug`, e.g.
    /// `leetcode:two-sum`, and each one counts once ever.
    case solve(problem: String)

    /// The 15 minutes given for finishing onboarding.
    case welcome

    /// An emergency pass: 15 minutes without earning them.
    case emergencyPass

    /// A short label for the menu's list of today's earning events.
    public var label: String {
        switch self {
        case .push(let repo):    return "Pushed to \(repo)"
        case .tick(let source):  return source
        case .solve(let problem):
            let slug = problem.split(separator: ":").last.map(String.init) ?? problem
            return "Solved \(slug)"
        case .welcome:           return "Welcome bonus"
        case .emergencyPass:     return "Emergency pass"
        }
    }

    /// Gifts are not earnings: they must not eat into the daily limit, and
    /// they must not count towards a streak.
    public var countsTowardDailyLimit: Bool {
        switch self {
        case .push, .tick, .solve:      return true
        case .welcome, .emergencyPass:  return false
        }
    }
}

/// One credited event, kept for the menu list, the streak and the dashboard.
public struct EarnRecord: Equatable, Codable, Sendable, Identifiable {
    public var id: UUID
    public var at: Date
    public var label: String
    public var seconds: Int
    /// False for the welcome bonus and emergency passes, so a day made only
    /// of gifts does not extend a streak.
    public var isEarned: Bool

    public init(id: UUID = UUID(), at: Date, label: String, seconds: Int, isEarned: Bool) {
        self.id = id
        self.at = at
        self.label = label
        self.seconds = seconds
        self.isEarned = isEarned
    }
}

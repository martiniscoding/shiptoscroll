import Foundation

/// Looks for newly solved problems on LeetCode and Codeforces
/// (CLAUDE.md section 4.4).
///
/// Public profile data only. We never ask for a password, and if either
/// service changes or goes down we fall back silently to time-based earning
/// rather than crashing or nagging.
public final class SolveChecker {

    /// Called with a stable problem id, `site:slug`. The vault refuses
    /// duplicates, so this may safely report the same problem twice.
    public var onSolve: ((String) -> Void)?

    /// Shipped behind a flag (SOLVE_BONUS_LIVE) so v1 can launch with the
    /// fields visible but the checking switched off.
    public var isLive = false

    public var leetCodeUsername: String?
    public var codeforcesHandle: String?

    private var timer: Timer?
    private let session: URLSession

    public init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        // A generic client name: nothing about the user goes out with it.
        config.httpAdditionalHeaders = ["User-Agent": "ShipToScroll/1.0"]
        session = URLSession(configuration: config)
    }

    public func start(every seconds: TimeInterval = 300) {
        stop()
        guard isLive else { return }
        let timer = Timer(timeInterval: seconds, repeats: true) { [weak self] _ in
            Task { await self?.check() }
        }
        timer.tolerance = seconds * 0.2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        Task { await check() }
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// One round of checking. Any failure is swallowed on purpose.
    public func check() async {
        if let handle = codeforcesHandle, !handle.isEmpty {
            for id in await codeforcesSolves(handle: handle) {
                await MainActor.run { self.onSolve?(id) }
            }
        }
        if let user = leetCodeUsername, !user.isEmpty {
            for id in await leetCodeSolves(username: user) {
                await MainActor.run { self.onSolve?(id) }
            }
        }
    }

    // MARK: Codeforces (official public API)

    private func codeforcesSolves(handle: String) async -> [String] {
        var components = URLComponents(string: "https://codeforces.com/api/user.status")!
        components.queryItems = [
            .init(name: "handle", value: handle),
            .init(name: "from", value: "1"),
            .init(name: "count", value: "50"),
        ]
        guard let url = components.url,
              let (data, _) = try? await session.data(from: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              root["status"] as? String == "OK",
              let results = root["result"] as? [[String: Any]]
        else { return [] }

        return results.compactMap { submission in
            guard submission["verdict"] as? String == "OK",
                  let problem = submission["problem"] as? [String: Any],
                  let index = problem["index"] as? String
            else { return nil }
            let contest = problem["contestId"] as? Int ?? 0
            return "codeforces:\(contest)\(index)"
        }
    }

    /// Verifies a handle exists before onboarding saves it.
    public func codeforcesExists(handle: String) async -> Bool {
        var components = URLComponents(string: "https://codeforces.com/api/user.info")!
        components.queryItems = [.init(name: "handles", value: handle)]
        guard let url = components.url,
              let (data, _) = try? await session.data(from: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return false }
        return root["status"] as? String == "OK"
    }

    // MARK: LeetCode (unofficial, may change at any time)

    private func leetCodeSolves(username: String) async -> [String] {
        let query = """
        {"query":"query recent($username: String!) { recentAcSubmissionList(username: $username, limit: 20) { titleSlug } }",
         "variables":{"username":"\(username.replacingOccurrences(of: "\"", with: ""))"}}
        """
        guard let url = URL(string: "https://leetcode.com/graphql") else { return [] }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = query.data(using: .utf8)

        guard let (data, _) = try? await session.data(for: request),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let payload = root["data"] as? [String: Any],
              let list = payload["recentAcSubmissionList"] as? [[String: Any]]
        else { return [] }

        return list.compactMap { item in
            (item["titleSlug"] as? String).map { "leetcode:\($0)" }
        }
    }

    /// Verifies a LeetCode profile exists before onboarding saves it.
    public func leetCodeExists(username: String) async -> Bool {
        let query = """
        {"query":"query u($username: String!) { matchedUser(username: $username) { username } }",
         "variables":{"username":"\(username.replacingOccurrences(of: "\"", with: ""))"}}
        """
        guard let url = URL(string: "https://leetcode.com/graphql") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = query.data(using: .utf8)

        guard let (data, _) = try? await session.data(for: request),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let payload = root["data"] as? [String: Any]
        else { return false }
        return payload["matchedUser"] is [String: Any]
    }
}

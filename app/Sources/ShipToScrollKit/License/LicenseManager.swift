import Foundation

/// The trial and the licence (CLAUDE.md sections 2 and 8).
///
/// Rules that matter:
/// - 7 days from first launch, no card.
/// - After that, a licence key is required.
/// - It must keep working offline. A licence that activated once stays
///   valid until a re-check actively says otherwise, so a flight or a flaky
///   connection never locks someone out of software they paid for.
/// - The Dodo *secret* API key is never in the app.
@MainActor
public final class LicenseManager: ObservableObject {

    public enum Status: Equatable, Sendable {
        case trial(daysLeft: Int)
        case licensed
        case expired

        public var allowsUse: Bool {
            switch self {
            case .trial, .licensed: return true
            case .expired:          return false
            }
        }
    }

    @Published public private(set) var status: Status = .trial(daysLeft: 7)
    @Published public private(set) var lastError: String?

    public static let trialDays = 7

    private let store: Store
    private let client: DodoClient

    public init(store: Store, client: DodoClient = DodoClient()) {
        self.store = store
        self.client = client
        refresh()
    }

    /// Works out where we stand without talking to anyone.
    public func refresh() {
        if Keychain.read() != nil {
            // A key we have already activated. Offline, that is enough.
            status = .licensed
            return
        }
        let start = store.state.firstLaunch ?? Date()
        let elapsed = Date().timeIntervalSince(start)
        let daysLeft = Self.trialDays - Int(elapsed / 86_400)
        status = daysLeft > 0 ? .trial(daysLeft: daysLeft) : .expired
    }

    /// Activates a key the user typed. Returns true on success.
    public func activate(key: String) async -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        lastError = nil

        do {
            try await client.activate(key: trimmed)
            Keychain.save(trimmed)
            status = .licensed
            return true
        } catch {
            lastError = (error as? DodoClient.Failure)?.message
                ?? "That key could not be checked. Try again in a moment."
            return false
        }
    }

    /// An occasional re-check. A failure is ignored on purpose: only a
    /// definite "this key is not valid" ever takes the app away.
    public func recheck() async {
        guard let key = Keychain.read() else { return }
        do {
            try await client.validate(key: key)
            status = .licensed
        } catch DodoClient.Failure.rejected {
            Keychain.delete()
            refresh()
        } catch {
            // Offline, or Dodo is down. Keep working.
        }
    }

    public func signOut() {
        Keychain.delete()
        refresh()
    }
}

/// The thin bit of Dodo Payments we touch from a customer's Mac.
///
/// IMPORTANT, and unresolved before launch: CLAUDE.md section 8 says never to
/// embed the Dodo secret API key in the app, and to use only the endpoints
/// meant for customer devices. The two calls below are written against the
/// customer-facing licence endpoints, which take the key itself rather than a
/// merchant secret.
///
/// **This must be checked against Dodo's current documentation before we take
/// money.** If activation turns out to require the secret key, the fix is the
/// one the spec already names: a tiny serverless function that holds the
/// secret and proxies these two calls, with `baseURL` pointed at it. Nothing
/// else in the app changes, which is why this type is the only place that
/// knows the URL.
public struct DodoClient: Sendable {

    public enum Failure: Error, Sendable {
        /// Dodo answered, and the answer was no.
        case rejected(String)
        /// We could not reach Dodo at all.
        case unreachable

        var message: String {
            switch self {
            case .rejected(let why): return why
            case .unreachable:       return "Could not reach the licence server."
            }
        }
    }

    /// Swap this for our own function's URL if the secret key turns out to
    /// be required.
    public var baseURL = URL(string: "https://live.dodopayments.com")!

    public init() {}

    public func activate(key: String) async throws {
        try await post("/licenses/activate", body: [
            "license_key": key,
            "name": Host.current().localizedName ?? "Mac",
        ])
    }

    public func validate(key: String) async throws {
        try await post("/licenses/validate", body: ["license_key": key])
    }

    private func post(_ path: String, body: [String: String]) async throws {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        request.timeoutInterval = 20

        let data: Data, response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw Failure.unreachable
        }

        guard let http = response as? HTTPURLResponse else { throw Failure.unreachable }
        if (200..<300).contains(http.statusCode) { return }

        // A 4xx is a real answer: this key is not good.
        if (400..<500).contains(http.statusCode) {
            let detail = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])
                .flatMap { $0?["message"] as? String }
            throw Failure.rejected(detail ?? "That licence key is not valid.")
        }
        // A 5xx is Dodo's problem, not the user's.
        throw Failure.unreachable
    }
}

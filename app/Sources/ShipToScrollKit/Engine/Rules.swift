import Foundation

/// One thing on a list: an app or a site.
///
/// Both of the app's lists (productive and distractions, CLAUDE.md section 3)
/// are made of these, so there is one matcher and two instances of it rather
/// than separate machinery for "coding apps" and "problem pages".
public enum Target: Codable, Hashable, Sendable {

    /// An app, matched on its bundle identifier, e.g. `com.microsoft.VSCode`.
    case app(bundleID: String, name: String)

    /// A site, matched on domain and optionally a path prefix.
    ///
    /// The domain matches itself and its subdomains, so `youtube.com` also
    /// catches `m.youtube.com`. The path prefix, when present, narrows it:
    /// `leetcode.com` + `/problems` earns on problem pages but not on the
    /// discussion feed, and `youtube.com` + `/shorts` is what later makes
    /// "block Shorts but not the rest" possible.
    case site(domain: String, pathPrefix: String?, name: String)

    /// What the user sees in Settings and in the menu.
    public var name: String {
        switch self {
        case .app(_, let name):       return name
        case .site(_, _, let name):   return name
        }
    }

    /// A site target parsed from whatever the user typed into "Add a site".
    /// Accepts `x.com`, `https://x.com/`, `youtube.com/shorts` and similar.
    public static func site(fromUserInput raw: String) -> Target? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !text.isEmpty else { return nil }

        // Drop a scheme if they pasted a full URL.
        if let range = text.range(of: "://") { text = String(text[range.upperBound...]) }
        // Drop anything after a space, and any query or fragment.
        text = text.components(separatedBy: CharacterSet(charactersIn: " ?#")).first ?? text
        guard !text.isEmpty else { return nil }

        var host = text
        var path: String? = nil
        if let slash = text.firstIndex(of: "/") {
            host = String(text[text.startIndex..<slash])
            let rest = String(text[slash...])
            // A bare trailing slash is not a path rule.
            if rest != "/" { path = rest.hasSuffix("/") ? String(rest.dropLast()) : rest }
        }

        if host.hasPrefix("www.") { host = String(host.dropFirst(4)) }
        // A domain needs at least one dot and no spaces to be worth saving.
        guard host.contains("."), !host.contains(" ") else { return nil }

        let label = host.split(separator: ".").first.map { $0.prefix(1).uppercased() + $0.dropFirst() }
        return .site(domain: host, pathPrefix: path, name: String(label ?? "Site"))
    }
}

/// A list of targets, with the matching logic. Used twice: once for the
/// productive list, once for distractions.
public struct RuleList: Codable, Equatable, Sendable {

    public var targets: [Target]

    public init(targets: [Target] = []) {
        self.targets = targets
    }

    public var isEmpty: Bool { targets.isEmpty }

    public mutating func add(_ target: Target) {
        guard !targets.contains(target) else { return }
        targets.append(target)
    }

    public mutating func remove(_ target: Target) {
        targets.removeAll { $0 == target }
    }

    /// The matching app target for a bundle identifier, if any.
    public func match(bundleID: String?) -> Target? {
        guard let bundleID, !bundleID.isEmpty else { return nil }
        let needle = bundleID.lowercased()
        return targets.first { target in
            if case .app(let id, _) = target { return id.lowercased() == needle }
            return false
        }
    }

    /// The matching site target for a URL, if any.
    public func match(url: String?) -> Target? {
        guard let url, let parts = Self.split(url) else { return nil }
        return targets.first { target in
            guard case .site(let domain, let prefix, _) = target else { return false }
            guard Self.host(parts.host, matchesDomain: domain) else { return false }
            guard let prefix, !prefix.isEmpty else { return true }
            return parts.path.hasPrefix(prefix.lowercased())
        }
    }

    /// True if the host is the domain or a subdomain of it. Compares whole
    /// labels so `notx.com` never matches a rule for `x.com`.
    static func host(_ host: String, matchesDomain domain: String) -> Bool {
        let host = host.lowercased(), domain = domain.lowercased()
        if host == domain { return true }
        return host.hasSuffix("." + domain)
    }

    /// Pulls the host and path out of a URL string without `URLComponents`,
    /// which is fussy about the `chrome://newtab` style URLs browsers hand
    /// back for empty tabs.
    static func split(_ url: String) -> (host: String, path: String)? {
        var text = url.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !text.isEmpty else { return nil }
        guard let range = text.range(of: "://") else { return nil }
        let scheme = String(text[text.startIndex..<range.lowerBound])
        // Only real web pages can be on a list. `chrome://`, `about:` and
        // `file://` are never blocked and never earn.
        guard scheme == "http" || scheme == "https" else { return nil }

        text = String(text[range.upperBound...])
        var host = text, path = "/"
        if let slash = text.firstIndex(of: "/") {
            host = String(text[text.startIndex..<slash])
            path = String(text[slash...])
        }
        // Strip credentials, port, and any query or fragment on the path.
        if let at = host.lastIndex(of: "@") { host = String(host[host.index(after: at)...]) }
        if let colon = host.firstIndex(of: ":") { host = String(host[host.startIndex..<colon]) }
        path = path.components(separatedBy: CharacterSet(charactersIn: "?#")).first ?? path
        guard !host.isEmpty else { return nil }
        return (host, path)
    }
}

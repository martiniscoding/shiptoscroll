import Foundation

/// Everything the app remembers, in one Codable struct.
///
/// Local only (CLAUDE.md section 7): a JSON file in Application Support. No
/// account, no sync, nothing leaves the Mac. The licence key is the one thing
/// that does *not* live here; it belongs in the Keychain.
public struct AppState: Codable, Equatable, Sendable {

    public var settings = EarnSettings()
    public var productive = RuleList()
    public var distractions = RuleList()

    /// Folders we watch for pushes, as paths.
    public var repoPaths: [String] = []
    /// The parent folder onboarding scanned, so Settings can rescan it.
    public var codeFolderPath: String?

    public var leetCodeUsername: String?
    public var codeforcesHandle: String?
    public var countProblemPages = true

    public var hasFinishedOnboarding = false
    public var firstLaunch: Date?
    public var playSounds = false
    public var launchAtLogin = true

    /// Show a Dock icon as well as the menu bar lamb.
    ///
    /// CLAUDE.md section 4.6 started out "menu bar only, no Dock icon", but a
    /// menu bar app with no Dock presence is easy to lose: there is nothing
    /// to click to bring it back, and it does not appear in Cmd-Tab. So it is
    /// a setting, on by default, and turning it off gives the original
    /// menu-bar-only behaviour.
    public var showDockIcon = true

    public var vault = VaultSnapshot()

    /// Earning history, for the dashboard. Trimmed to 90 days
    /// (CLAUDE.md section 7).
    public var history: [EarnRecord] = []

    /// Scrolling history: the other half of the ship ratio. Same shape, but
    /// each record is time *spent* rather than earned, labelled with what was
    /// on screen. Written in one-minute lumps rather than per second, or a
    /// day of scrolling would be tens of thousands of rows.
    public var scrollHistory: [EarnRecord] = []

    public init() {}

    public var repos: [URL] {
        repoPaths.map { URL(fileURLWithPath: $0) }
    }
}

/// Reads and writes `AppState`.
///
/// Writes are debounced and atomic: the app saves after nearly every event,
/// and we would rather coalesce those than hammer the disk or risk a
/// half-written file if the Mac loses power.
public final class Store {

    public private(set) var state: AppState
    private let url: URL
    private var saveWorkItem: DispatchWorkItem?
    private let queue = DispatchQueue(label: "com.shiptoscroll.store", qos: .utility)

    public init(url: URL? = nil) {
        self.url = url ?? Self.defaultURL()
        self.state = Self.load(from: self.url) ?? AppState()
        if state.firstLaunch == nil {
            state.firstLaunch = Date()
            saveNow()
        }
    }

    public static func defaultURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let folder = base.appendingPathComponent("ShipToScroll", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("state.json")
    }

    private static func load(from url: URL) -> AppState? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(AppState.self, from: data)
    }

    /// Changes the state and schedules a save.
    public func update(_ change: (inout AppState) -> Void) {
        change(&state)
        scheduleSave()
    }

    private func scheduleSave() {
        saveWorkItem?.cancel()
        let snapshot = state
        let work = DispatchWorkItem { [url] in Self.write(snapshot, to: url) }
        saveWorkItem = work
        queue.asyncAfter(deadline: .now() + 1.5, execute: work)
    }

    /// Writes immediately. Called on quit, where a debounce would lose data.
    public func saveNow() {
        saveWorkItem?.cancel()
        let snapshot = state
        queue.sync { Self.write(snapshot, to: url) }
    }

    private static func write(_ state: AppState, to url: URL) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        // Atomic, so a crash mid-write cannot leave a truncated file that
        // would read back as "no settings at all".
        try? data.write(to: url, options: .atomic)
    }

    // MARK: History

    /// Records an earning event and drops anything older than 90 days.
    public func record(_ event: EarnRecord) {
        update { state in
            state.history.append(event)
            Self.trim(&state.history)
        }
    }

    /// Records time spent on a distraction.
    public func recordScroll(_ event: EarnRecord) {
        update { state in
            state.scrollHistory.append(event)
            Self.trim(&state.scrollHistory)
        }
    }

    private static func trim(_ records: inout [EarnRecord]) {
        let cutoff = Date().addingTimeInterval(-90 * 86_400)
        records.removeAll { $0.at < cutoff }
    }

    /// "Delete history" in Settings (CLAUDE.md section 7).
    public func deleteHistory() {
        update {
            $0.history.removeAll()
            $0.scrollHistory.removeAll()
        }
        saveNow()
    }

    /// "Export history": the events as JSON the user can keep.
    public func exportHistory() -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(["earned": state.history, "scrolled": state.scrollHistory])
    }
}

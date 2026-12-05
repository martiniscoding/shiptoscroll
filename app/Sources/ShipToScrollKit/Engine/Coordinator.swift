import Foundation
import AppKit
import SwiftUI
import UserNotifications

/// The one object that owns everything and closes the core loop
/// (CLAUDE.md section 11):
///
///     blocked -> earn (push / code / solve) -> unlocked
///             -> vault drains -> blocked again
///
/// Every part below does one job and talks only to the vault. This type is
/// the wiring between them, and it is the only place that knows about all of
/// them at once.
@MainActor
public final class Coordinator: ObservableObject {

    // MARK: Published state, read by the menu bar and Settings

    @Published public private(set) var isLocked = true
    @Published public private(set) var secondsLeft = 0
    @Published public private(set) var todaysEvents: [EarnRecord] = []
    @Published public private(set) var streak = 0
    @Published public private(set) var passesLeft = 3
    /// What is draining the vault right now, for the menu's hint line.
    @Published public private(set) var drainingFrom: String?

    // MARK: Parts

    public let store: Store
    public let vault: VaultEngine
    public let browsers = BrowserMonitor()
    public let presence = Presence()
    public let solves = SolveChecker()
    private let pushes = PushWatcher()
    private let appBlocker = AppBlocker()
    private var siteBlocker: SiteBlocker!
    private var activity: ActivityTracker!

    private var drainTimer: Timer?
    private var sweepTimer: Timer?
    /// Set by the slower all-windows scan, so a blocked site on a second
    /// monitor keeps draining even while something else is frontmost.
    private var distractionInOtherWindow: String?
    private var ticksSinceFullScan = 0
    /// Seconds drained since the last write, per distraction. Flushed a
    /// minute at a time so a day of scrolling is sixty rows, not 86,400.
    private var pendingDrain: [String: Int] = [:]

    // MARK: Lifecycle

    public init(store: Store = Store()) {
        self.store = store
        self.vault = VaultEngine(settings: store.state.settings,
                                 clock: SystemClock(),
                                 snapshot: store.state.vault)

        siteBlocker = SiteBlocker(browsers: browsers) { [weak self] in
            self?.store.state.distractions ?? RuleList()
        }
        activity = ActivityTracker(
            browsers: browsers,
            presence: presence,
            productive: { [weak self] in self?.store.state.productive ?? RuleList() },
            tickSeconds: { [weak self] in self?.store.state.settings.tickSeconds ?? 300 })

        wireUp()
    }

    private func wireUp() {
        // Earning: a productive tick.
        activity.onEarn = { [weak self] source in
            self?.credit(.tick(source: source))
        }
        // Earning: a push landed.
        pushes.onPush = { [weak self] repo in
            self?.credit(.push(repo: repo))
            self?.notify(title: "+\(self?.store.state.settings.minutesPerPush ?? 15) minutes earned.",
                         body: "Pushed to \(repo).")
        }
        // Earning: a newly solved problem.
        solves.onSolve = { [weak self] problem in
            guard let self else { return }
            let seconds = self.vault.credit(.solve(problem: problem))
            guard seconds > 0 else { return }   // already counted
            self.afterCredit()
            self.notify(title: "+\(seconds / 60) minutes earned.", body: "Problem solved.")
        }
        // Locking and unlocking the moment the balance crosses zero.
        vault.onLockStateChange = { [weak self] locked in
            Task { @MainActor in self?.applyLockState(locked) }
        }
        // Leaving the Mac ends any visit in progress.
        presence.onChange = { [weak self] present in
            if !present { self?.drainingFrom = nil }
        }
    }

    /// Starts every timer and watcher. Called once the user is past
    /// onboarding.
    public func start() {
        vault.settings = store.state.settings
        vault.rollIfNeeded()

        activity.start()
        pushes.watch(repos: store.state.repos)

        solves.isLive = FeatureFlags.solveBonusLive
        solves.leetCodeUsername = store.state.leetCodeUsername
        solves.codeforcesHandle = store.state.codeforcesHandle
        solves.start()

        startDrainTimer()
        applyLockState(vault.isLocked)
        refresh()
    }

    public func stop() {
        activity.stop()
        pushes.stop()
        solves.stop()
        drainTimer?.invalidate()
        sweepTimer?.invalidate()
        flushAllDrain()
        save()
    }

    // MARK: Earning

    private func credit(_ event: VaultEvent) {
        let seconds = vault.credit(event)
        guard seconds > 0 else { return }
        store.record(EarnRecord(at: Date(),
                                label: event.label,
                                seconds: seconds,
                                isEarned: event.countsTowardDailyLimit))
        afterCredit()
    }

    private func afterCredit() {
        refresh()
        save()
    }

    /// The welcome bonus, given once when onboarding finishes.
    public func giveWelcomeBonus() {
        credit(.welcome)
    }

    /// Called by the last onboarding step. Lives here rather than in the
    /// view so the view never touches the store directly.
    func finishOnboarding(with model: OnboardingModel) {
        model.finish(into: self)
    }

    /// "Use a pass" in the menu. Returns false when the month's three are
    /// gone (CLAUDE.md section 3.3).
    @discardableResult
    public func useEmergencyPass() -> Bool {
        let seconds = vault.credit(.emergencyPass)
        guard seconds > 0 else { return false }
        afterCredit()
        notify(title: "Meeeh. Fine. Just this once.",
               body: "\(seconds / 60) minutes, no earning required.")
        return true
    }

    /// "Lock now" in the menu.
    public func lockNow() {
        vault.lockNow()
        refresh()
        save()
    }

    // MARK: Draining

    /// One second at a time, because the vault is a countdown the user is
    /// watching. The expensive all-windows scan runs once every five ticks
    /// instead (CLAUDE.md section 4.3 polls about once a second).
    private func startDrainTimer() {
        drainTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.drainTick() }
        }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        drainTimer = timer
    }

    private func drainTick() {
        vault.rollIfNeeded()
        guard !vault.isLocked else { refresh(); return }
        guard presence.isUserPresent else { drainingFrom = nil; refresh(); return }

        // Cheap path: a blocked app frontmost, or the frontmost browser
        // showing a blocked site. No Apple Events unless a browser is front.
        var visible = siteBlocker.frontmostDistractionApp()
        if visible == nil, let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier,
           let browser = SupportedBrowser.allCases.first(where: { $0.bundleID == front }),
           let url = browsers.activeTabURL(of: browser),
           !url.hasPrefix(SiteBlocker.lockPage),
           let target = store.state.distractions.match(url: url) {
            visible = target.name
        }

        // Slower path: every other window, so a second monitor still counts.
        ticksSinceFullScan += 1
        if ticksSinceFullScan >= 5 {
            ticksSinceFullScan = 0
            distractionInOtherWindow = siteBlocker.visibleDistraction()
        }

        let source = visible ?? distractionInOtherWindow
        drainingFrom = source
        if let source {
            vault.drain(seconds: 1)
            pendingDrain[source, default: 0] += 1
            flushDrain(for: source)
        }
        refresh()
    }

    /// Writes a minute of scrolling to history once it has added up.
    private func flushDrain(for source: String) {
        guard let seconds = pendingDrain[source], seconds >= 60 else { return }
        pendingDrain[source] = 0
        store.recordScroll(EarnRecord(at: Date(), label: source,
                                      seconds: seconds, isEarned: false))
    }

    /// Writes any part-minute left over, so quitting mid-scroll does not
    /// lose it.
    private func flushAllDrain() {
        for (source, seconds) in pendingDrain where seconds > 0 {
            store.recordScroll(EarnRecord(at: Date(), label: source,
                                          seconds: seconds, isEarned: false))
        }
        pendingDrain.removeAll()
    }

    // MARK: Locking

    private func applyLockState(_ locked: Bool) {
        isLocked = locked
        if locked {
            appBlocker.reset()
            startSweep()
            enforce()
            notify(title: "Meh. Locked.", body: "Ship something to fill the vault.")
        } else {
            sweepTimer?.invalidate()
            sweepTimer = nil
            distractionInOtherWindow = nil
        }
        refresh()
        save()
    }

    /// While locked, walk every tab of every window every few seconds. This
    /// is what kills background tabs and picture-in-picture video.
    private func startSweep() {
        sweepTimer?.invalidate()
        let timer = Timer(timeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.enforce() }
        }
        timer.tolerance = 1.0
        RunLoop.main.add(timer, forMode: .common)
        sweepTimer = timer
    }

    private func enforce() {
        guard vault.isLocked else { return }
        siteBlocker.sweep()
        appBlocker.enforce(distractions: store.state.distractions)
    }

    // MARK: Housekeeping

    private func refresh() {
        secondsLeft = vault.secondsLeft
        isLocked = vault.isLocked
        todaysEvents = vault.todaysEvents.reversed()
        streak = vault.streak
        passesLeft = vault.passesLeft
    }

    private func save() {
        store.update { $0.vault = vault.snapshot }
    }

    /// Settings changed: push the new numbers into the parts that cache them.
    public func settingsDidChange() {
        vault.settings = store.state.settings
        activity.restart()
        pushes.watch(repos: store.state.repos)
        solves.leetCodeUsername = store.state.leetCodeUsername
        solves.codeforcesHandle = store.state.codeforcesHandle
        refresh()
        store.saveNow()
    }

    // MARK: Notifications

    public func requestNotificationPermission() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func notify(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if store.state.playSounds { content.sound = .default }
        let request = UNNotificationRequest(identifier: UUID().uuidString,
                                            content: content,
                                            trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: Today's story, for the menu

    /// "52 min (37 coding, 15 pushes)" (CLAUDE.md section 5.2).
    public var todaysSummary: String {
        let parts = vault.todaysBreakdown
        let total = parts.time + parts.pushes + parts.solves
        guard total > 0 else { return "Nothing earned yet today." }

        var pieces: [String] = []
        if parts.time > 0 { pieces.append("\(parts.time / 60) coding") }
        if parts.pushes > 0 { pieces.append("\(parts.pushes / 60) pushes") }
        if parts.solves > 0 { pieces.append("\(parts.solves / 60) solved") }
        return "\(total / 60) min (\(pieces.joined(separator: ", ")))"
    }

    public var pushesToday: Int {
        vault.todaysEvents.filter { $0.label.hasPrefix("Pushed to") }.count
    }
}

/// Flags that decide what ships (CLAUDE.md sections 4.4 and 10). The same
/// name exists in web/src/config.ts.
public enum FeatureFlags {
    /// The solve bonus goes live in v1.1.
    public static let solveBonusLive = false
}

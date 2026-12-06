import Foundation
import AppKit

/// Turns the choices made in onboarding into real state, and fills the three
/// "found on this Mac" lists with what is actually there.
///
/// The seven screens were built against sample data. This is the seam where
/// they meet the engine: nothing in the views changes, they still only read
/// `model.repos`, `model.codingApps` and `model.browsers`.
/// `OnboardingModel.Browser` is the row shown in the permissions step;
/// `SupportedBrowser` is the engine's idea of a browser we can script. The
/// two are deliberately named apart, because inside an extension on
/// `OnboardingModel` a nested type would quietly win over a top-level one.
extension OnboardingModel {

    // MARK: Scanning this Mac

    /// Replaces the sample lists with the real ones. Called when the window
    /// opens, off the main thread for the folder scan since a large `~/code`
    /// takes a moment.
    func scanThisMac() {
        // Coding apps that are genuinely installed, pre-selected.
        let installed = InstalledApps.installedCodingApps()
        if !installed.isEmpty {
            codingApps = installed.map { target in
                Choice(name: target.name,
                       isOn: true,
                       logo: logo(for: target),
                       target: target)
            }
        }

        // Distraction apps that are genuinely installed. X stays ticked, the
        // rest do not (CLAUDE.md section 5.1 step 2).
        let distractions = InstalledApps.installedDistractionApps()
        if !distractions.isEmpty {
            blockedApps = distractions.map { target in
                Choice(name: target.name,
                       isOn: target.name == "X",
                       logo: logo(for: target),
                       target: target)
            }
        }

        // Only browsers that are installed get an Allow button.
        browsers = SupportedBrowser.installed.map { browser in
            OnboardingModel.Browser(name: browser.name,
                                    allowed: false,
                                    logo: .app(browser.bundleID, fallback: mark(for: browser)))
        }

        pickCodeFolder()
        rescanRepos()
    }

    /// Picks a sensible default code folder for this Mac.
    ///
    /// `~/code` is the spec's default, but plenty of people keep their work
    /// somewhere else and landing on step 3 with an empty list looks broken.
    /// So we try the usual homes in order and take the first that actually
    /// holds a git repo, falling back to `~/code` if none do.
    private func pickCodeFolder() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let candidates = ["code", "Code", "Developer", "Projects", "dev", "src",
                          "Documents", "Desktop"]

        for name in candidates {
            let folder = home.appendingPathComponent(name)
            guard FileManager.default.fileExists(atPath: folder.path) else { continue }
            guard !PushWatcher.findRepos(under: folder, maxDepth: 1).isEmpty else { continue }
            codeFolder = "~/" + name
            return
        }
        codeFolder = "~/code"
    }

    /// Looks for git repos under the chosen code folder.
    func rescanRepos() {
        let folder = NSString(string: codeFolder).expandingTildeInPath
        let url = URL(fileURLWithPath: folder)
        guard FileManager.default.fileExists(atPath: folder) else {
            repos = []
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let found = PushWatcher.findRepos(under: url)
            DispatchQueue.main.async {
                self.repos = found.map { repo in
                    Choice(name: repo.lastPathComponent, isOn: true, path: repo.path)
                }
            }
        }
    }

    private func logo(for target: Target) -> Logo? {
        guard case .app(let id, _) = target else { return nil }
        return .app(id, fallback: .terminal)
    }

    private func mark(for browser: SupportedBrowser) -> BrandMark {
        switch browser {
        case .safari: return .safari
        case .chrome: return .chrome
        case .brave:  return .chrome
        case .edge:   return .chrome
        case .arc:    return .arc
        }
    }

    // MARK: Permissions

    /// Asks a browser a harmless question, which is what makes macOS show
    /// the Automation prompt (CLAUDE.md section 4.3).
    ///
    /// The question is an Apple Event, so it waits on the browser and must
    /// not run on the main thread; `permission(for:)` is async for that
    /// reason, and the button stays live while the prompt is up.
    func requestPermission(for row: OnboardingModel.Browser, using monitor: BrowserMonitor) {
        guard let browser = SupportedBrowser.allCases.first(where: { $0.name == row.name })
        else { return }

        Task { @MainActor in
            // The browser has to be running for the prompt to appear at all.
            if !browser.isRunning,
               let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: browser.bundleID) {
                let config = NSWorkspace.OpenConfiguration()
                config.activates = false
                _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: config)
                // Launching is not the same as being ready to answer.
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
            applyPermission(browser, await monitor.permission(for: browser), row: row)
        }
    }

    private func applyPermission(_ browser: SupportedBrowser,
                                 _ result: BrowserMonitor.Permission,
                                 row: OnboardingModel.Browser) {
        guard let index = browsers.firstIndex(of: row) else { return }
        browsers[index].allowed = (result == .granted)
    }

    // MARK: Connecting a profile

    /// Checks that a LeetCode username really exists before saving it.
    ///
    /// Public profile data only, and never a password (CLAUDE.md section
    /// 4.4). A failure to reach the site is told apart from a profile that
    /// is genuinely not there, because they need different advice.
    func connectLeetCode(using checker: SolveChecker) async {
        let name = leetCodeUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { leetCodeState = .idle; return }
        leetCodeState = .checking
        switch await checker.leetCodeExists(username: name) {
        case .found:       leetCodeState = .connected
        case .missing:     leetCodeState = .notFound
        case .unreachable: leetCodeState = .unreachable
        }
    }

    /// The same for a Codeforces handle, over their official public API.
    func connectCodeforces(using checker: SolveChecker) async {
        let handle = codeforcesHandle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !handle.isEmpty else { codeforcesState = .idle; return }
        codeforcesState = .checking
        switch await checker.codeforcesExists(handle: handle) {
        case .found:       codeforcesState = .connected
        case .missing:     codeforcesState = .notFound
        case .unreachable: codeforcesState = .unreachable
        }
    }

    // MARK: Finishing

    /// Writes everything the user chose into the store, gives the welcome
    /// bonus and starts the engine.
    @MainActor
    func finish(into coordinator: Coordinator) {
        coordinator.store.update { state in
            // The two lists.
            var distractions = RuleList()
            for choice in websites where choice.isOn {
                if let target = choice.target { distractions.add(target) }
            }
            for choice in blockedApps where choice.isOn {
                guard let target = choice.target else { continue }
                if case .app(let id, _) = target, !AppBlocker.canBlock(bundleID: id) { continue }
                distractions.add(target)
            }
            // X and Twitter are the same site, so blocking one blocks both.
            if distractions.match(url: "https://x.com/") != nil {
                distractions.add(.site(domain: "twitter.com", pathPrefix: nil, name: "X"))
            }
            state.distractions = distractions

            var productive = RuleList()
            for choice in codingApps where choice.isOn {
                if let target = choice.target { productive.add(target) }
            }
            if countProblemTime {
                for target in InstalledApps.problemPages { productive.add(target) }
            }
            state.productive = productive

            // Repos.
            state.repoPaths = repos.filter(\.isOn).compactMap(\.path)
            state.codeFolderPath = NSString(string: codeFolder).expandingTildeInPath

            // Rules.
            state.settings.minutesPerPush = minutesPerPush
            state.settings.minutesPerProductiveHour = minutesPerCodingHour
            state.settings.dayStartHour = dayStartHour
            state.settings.dailyLimitMinutes = {
                switch dailyLimit {
                case .twoHours:   return 120
                case .threeHours: return 180
                case .fourHours:  return 240
                case .none:       return nil
                }
            }()

            // Problem solving.
            state.countProblemPages = countProblemTime
            // Only a verified handle is saved. An unchecked or wrong one
            // would simply never pay a bonus, with nothing to show why.
            state.leetCodeUsername = leetCodeState.isGood ? leetCodeUsername : nil
            state.codeforcesHandle = codeforcesState.isGood ? codeforcesHandle : nil

            state.launchAtLogin = openAtLogin
            state.hasFinishedOnboarding = true
        }

        LoginItem.setEnabled(openAtLogin)
        coordinator.store.saveNow()
        coordinator.settingsDidChange()
        coordinator.giveWelcomeBonus()
        coordinator.start()

        // Keep or drop the Dock icon, according to the setting.
        DockIcon.apply(show: coordinator.store.state.showDockIcon)
    }
}

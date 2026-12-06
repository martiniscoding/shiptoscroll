import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// The Settings window (CLAUDE.md section 5.3).
///
/// Five tabs rather than one long scroll, because the two lists are the part
/// people actually come here to change and they deserve the room.
public struct SettingsWindow: View {
    @ObservedObject var coordinator: Coordinator

    public init(coordinator: Coordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        TabView {
            ListsTab(coordinator: coordinator, kind: .distractions)
                .tabItem { Label("Distractions", systemImage: "lock") }
            ListsTab(coordinator: coordinator, kind: .productive)
                .tabItem { Label("Productive", systemImage: "hammer") }
            ReposTab(coordinator: coordinator)
                .tabItem { Label("Repos", systemImage: "arrow.up.circle") }
            RulesTab(coordinator: coordinator)
                .tabItem { Label("Rules", systemImage: "slider.horizontal.3") }
            GeneralTab(coordinator: coordinator)
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .frame(width: 620, height: 500)
        .background(Token.sky)
    }
}

/// Drops the system list background and puts our own card behind it, so a
/// list reads like every other card in the app instead of like a stock
/// AppKit table.
private struct ListCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(RoundedRectangle(cornerRadius: Metrics.cardRadius).fill(Token.surface))
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.cardRadius)
                    .stroke(Token.line, lineWidth: 1)
            )
    }
}

// MARK: The two lists

/// One tab, used twice: the productive list and the distractions list are the
/// same thing with different defaults (CLAUDE.md section 3).
private struct ListsTab: View {
    @ObservedObject var coordinator: Coordinator

    enum Kind { case productive, distractions }
    let kind: Kind

    @State private var newSite = ""
    @State private var warning: String?

    private var list: RuleList {
        kind == .productive ? coordinator.store.state.productive : coordinator.store.state.distractions
    }

    private var blurb: String {
        kind == .productive
            ? "Apps and sites that fill your vault while they are frontmost."
            : "Apps and sites that are locked, and that drain the vault while open."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(blurb)
                .font(.system(size: 12))
                .foregroundStyle(Token.muted)

            List {
                ForEach(list.targets, id: \.self) { target in
                    HStack(spacing: 10) {
                        TargetIcon(target: target)
                        Text(target.name).foregroundStyle(Token.ink)
                        if case .site(let domain, let path, _) = target {
                            Text(domain + (path ?? ""))
                                .font(Fonts.mono(11))
                                .foregroundStyle(Token.muted)
                        }
                        Spacer()
                        Button {
                            remove(target)
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Token.muted)
                    }
                }
            }
            .listStyle(.inset)
            .modifier(ListCard())

            if let warning {
                NoteBox(text: warning)
            }

            HStack(spacing: 8) {
                TextField("Add a site, e.g. x.com or youtube.com/shorts", text: $newSite)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(addSite)
                Button("Add", action: addSite)
                Button("Add app…", action: addApp)
            }
        }
        .padding(18)
    }

    private func addSite() {
        guard let target = Target.site(fromUserInput: newSite) else {
            warning = "That does not look like a site. Try x.com."
            return
        }
        warning = nil
        newSite = ""
        mutate { $0.add(target) }
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url,
              let target = InstalledApps.target(forAppAt: url) else { return }

        // Refuse the apps that would make the Mac unusable, and raise an
        // eyebrow at the ones the user earns with (CLAUDE.md section 4.5).
        if case .app(let id, let name) = target, kind == .distractions {
            guard AppBlocker.canBlock(bundleID: id) else {
                warning = "\(name) keeps the Mac working. That one stays."
                return
            }
            if AppBlocker.isEarningApp(bundleID: id, productive: coordinator.store.state.productive) {
                warning = AppBlocker.warning(forBlocking: name)
            }
        }
        mutate { $0.add(target) }
    }

    private func remove(_ target: Target) {
        mutate { $0.remove(target) }
    }

    private func mutate(_ change: (inout RuleList) -> Void) {
        coordinator.store.update { state in
            if kind == .productive { change(&state.productive) } else { change(&state.distractions) }
        }
        coordinator.settingsDidChange()
    }
}

// MARK: Repos

private struct ReposTab: View {
    @ObservedObject var coordinator: Coordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Each push to one of these adds \(coordinator.store.state.settings.minutesPerPush) minutes. Only pushes made from this Mac count.")
                .font(.system(size: 12))
                .foregroundStyle(Token.muted)
                .fixedSize(horizontal: false, vertical: true)

            List {
                ForEach(coordinator.store.state.repoPaths, id: \.self) { path in
                    HStack {
                        Text(URL(fileURLWithPath: path).lastPathComponent)
                            .foregroundStyle(Token.ink)
                        Text(path.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                            .font(Fonts.mono(11))
                            .foregroundStyle(Token.muted)
                            .lineLimit(1)
                            .truncationMode(.head)
                        Spacer()
                        Button {
                            coordinator.store.update { $0.repoPaths.removeAll { $0 == path } }
                            coordinator.settingsDidChange()
                        } label: { Image(systemName: "minus.circle") }
                            .buttonStyle(.plain)
                            .foregroundStyle(Token.muted)
                    }
                }
            }
            .listStyle(.inset)
            .modifier(ListCard())

            HStack {
                Button("Add a folder…", action: addFolder)
                Button("Rescan", action: rescan)
                    .disabled(coordinator.store.state.codeFolderPath == nil)
            }
        }
        .padding(18)
    }

    private func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let found = PushWatcher.findRepos(under: url)
        coordinator.store.update { state in
            state.codeFolderPath = url.path
            for repo in found where !state.repoPaths.contains(repo.path) {
                state.repoPaths.append(repo.path)
            }
        }
        coordinator.settingsDidChange()
    }

    private func rescan() {
        guard let path = coordinator.store.state.codeFolderPath else { return }
        let found = PushWatcher.findRepos(under: URL(fileURLWithPath: path))
        coordinator.store.update { state in
            for repo in found where !state.repoPaths.contains(repo.path) {
                state.repoPaths.append(repo.path)
            }
        }
        coordinator.settingsDidChange()
    }
}

// MARK: Rules

private struct RulesTab: View {
    @ObservedObject var coordinator: Coordinator

    private var settings: Binding<EarnSettings> {
        Binding(get: { coordinator.store.state.settings },
                set: { new in
                    coordinator.store.update { $0.settings = new }
                    coordinator.settingsDidChange()
                })
    }

    var body: some View {
        Form {
            Section("Earning") {
                Stepper("Each push adds \(settings.wrappedValue.minutesPerPush) min",
                        value: settings.minutesPerPush, in: 1...120, step: 5)
                Stepper("Every hour of work adds \(settings.wrappedValue.minutesPerProductiveHour) min",
                        value: settings.minutesPerProductiveHour, in: 1...60, step: 5)
                Stepper("Each solved problem adds \(settings.wrappedValue.minutesPerSolve) min",
                        value: settings.minutesPerSolve, in: 1...120, step: 5)
            }

            Section("Limits") {
                Picker("Daily limit", selection: Binding(
                    get: { coordinator.store.state.settings.dailyLimitMinutes ?? 0 },
                    set: { new in
                        coordinator.store.update { $0.settings.dailyLimitMinutes = new == 0 ? nil : new }
                        coordinator.settingsDidChange()
                    })) {
                        Text("2 hours").tag(120)
                        Text("3 hours").tag(180)
                        Text("4 hours").tag(240)
                        Text("No limit").tag(0)
                    }

                Picker("Day starts at", selection: settings.dayStartHour) {
                    ForEach([0, 3, 4, 5, 6], id: \.self) { hour in
                        Text(hour == 0 ? "Midnight" : "\(hour):00 AM").tag(hour)
                    }
                }

                Stepper("Emergency passes: \(settings.wrappedValue.passesPerMonth) a month",
                        value: settings.passesPerMonth, in: 0...10)
            }

            Section {
                Text("The vault clears to zero at the start of each day. Nothing carries over.")
                    .font(.system(size: 11))
                    .foregroundStyle(Token.muted)
            }
        }
        .formStyle(.grouped)
        .padding(4)
    }
}

// MARK: General

private struct GeneralTab: View {
    @ObservedObject var coordinator: Coordinator
    @State private var exported: String?
    /// Automation permission per browser, filled in off the main thread.
    /// Empty means "not asked yet", which the view shows as "Checking…".
    @State private var permissions: [SupportedBrowser: BrowserMonitor.Permission] = [:]

    var body: some View {
        Form {
            Section("Problem solving") {
                TextField("LeetCode username", text: Binding(
                    get: { coordinator.store.state.leetCodeUsername ?? "" },
                    set: { value in
                        coordinator.store.update { $0.leetCodeUsername = value.isEmpty ? nil : value }
                    }))
                TextField("Codeforces handle", text: Binding(
                    get: { coordinator.store.state.codeforcesHandle ?? "" },
                    set: { value in
                        coordinator.store.update { $0.codeforcesHandle = value.isEmpty ? nil : value }
                    }))
                if !FeatureFlags.solveBonusLive {
                    Text("The solve bonus is coming soon. Time on problem pages already counts.")
                        .font(.system(size: 11))
                        .foregroundStyle(Token.muted)
                }
            }

            Section("App") {
                Toggle("Open at login", isOn: Binding(
                    get: { coordinator.store.state.launchAtLogin },
                    set: { on in
                        coordinator.store.update { $0.launchAtLogin = on }
                        LoginItem.setEnabled(on)
                    }))
                Toggle("Play a sound on unlock", isOn: Binding(
                    get: { coordinator.store.state.playSounds },
                    set: { on in coordinator.store.update { $0.playSounds = on } }))
                Toggle("Show an icon in the Dock", isOn: Binding(
                    get: { coordinator.store.state.showDockIcon },
                    set: { on in
                        coordinator.store.update { $0.showDockIcon = on }
                        DockIcon.apply(show: on)
                    }))
                Text("With this off, ShipToScroll lives only in the menu bar.")
                    .font(.system(size: 11))
                    .foregroundStyle(Token.muted)
            }

            Section("Your data") {
                Text("Stats stay on this Mac for 90 days. Code never leaves it.")
                    .font(.system(size: 11))
                    .foregroundStyle(Token.muted)
                HStack {
                    Button("Export history…", action: exportHistory)
                    Button("Delete history") { coordinator.store.deleteHistory() }
                }
                if let exported {
                    Text(exported).font(.system(size: 11)).foregroundStyle(Token.muted)
                }
            }

            Section("Permissions") {
                ForEach(SupportedBrowser.installed, id: \.self) { browser in
                    HStack {
                        Text(browser.name)
                        Spacer()
                        // Read from state, never asked here: see `checkPermissions`.
                        switch permissions[browser] {
                        case .granted: Text("Allowed").foregroundStyle(Token.muted)
                        case .denied:  Button("Open System Settings") { LoginItem.openAutomationSettings() }
                        case .unknown: Text("Not running").foregroundStyle(Token.muted)
                        case nil:      Text("Checking…").foregroundStyle(Token.muted)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding(4)
        .task { await checkPermissions() }
        // A browser the user started (or allowed) while they were away shows
        // up when they come back, without a poll running the whole time.
        .onReceive(NotificationCenter.default.publisher(
            for: NSApplication.didBecomeActiveNotification)
        ) { _ in
            Task { await checkPermissions() }
        }
    }

    /// Asks each installed browser whether we may automate it.
    ///
    /// This cannot happen in `body`: the question is an Apple Event, which
    /// blocks and pumps a nested event loop until the browser answers, and
    /// doing that mid-layout crashed the app (AttributeGraph aborts when
    /// SwiftUI re-enters its own update). Asking here instead means the
    /// answers arrive a moment after the window opens, which is fine, and
    /// the browsers are asked once rather than on every redraw.
    private func checkPermissions() async {
        for browser in SupportedBrowser.installed {
            let state = await coordinator.browsers.permission(for: browser)
            permissions[browser] = state
        }
    }

    private func exportHistory() {
        guard let data = coordinator.store.exportHistory() else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "shiptoscroll-history.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? data.write(to: url)
        exported = "Saved to \(url.lastPathComponent)."
    }
}

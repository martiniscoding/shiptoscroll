import SwiftUI
import AppKit

/// Entry point.
///
/// The app is a menu bar app (CLAUDE.md section 4.6): no Dock icon, no main
/// window. Onboarding opens once on first launch and the windows are opened
/// from the menu after that.
public struct ShipToScrollApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var coordinator = Coordinator()
    @StateObject private var license: LicenseManager

    public init() {
        // Instrument Serif and JetBrains Mono ship inside the app bundle and
        // have to be registered before any view asks for them.
        Fonts.registerBundledFonts()
        // The design system is one light palette (CLAUDE.md section 6): there
        // is no dark set of tokens. Without this, a Mac in dark mode leaves
        // every surface AppKit draws for us — the Settings tab bar, its
        // lists, text fields, menus — dark behind our navy text, and the
        // window stops looking like the app we designed. Pinning the whole
        // app to the light appearance is what keeps the two in step.
        NSApplication.shared.appearance = NSAppearance(named: .aqua)
        // The licence manager reads the same store the coordinator does, so
        // the trial clock starts from the first launch already recorded.
        _license = StateObject(wrappedValue: LicenseManager(store: Store()))
    }

    public var body: some Scene {
        // The menu bar itself. `.menuBarExtraStyle(.window)` gives us a panel
        // we can lay out freely rather than a list of menu items.
        MenuBarExtra {
            MenuBarView(coordinator: coordinator)
                .preferredColorScheme(.light)
        } label: {
            MenuBarLabel(coordinator: coordinator)
                .modifier(LaunchRouter(coordinator: coordinator, license: license))
                .modifier(DockReopenHandler())
        }
        .menuBarExtraStyle(.window)

        Window("ShipToScroll", id: "onboarding") {
            OnboardingWindow()
                .environmentObject(coordinator)
                .preferredColorScheme(.light)
        }
        .windowResizability(.contentSize)
        .commandsRemoved()

        Window("Licence", id: "license") {
            LicenseWindow(license: license)
                .preferredColorScheme(.light)
        }
        .windowResizability(.contentSize)
        .commandsRemoved()

        Window("Settings", id: "settings") {
            SettingsWindow(coordinator: coordinator)
                .preferredColorScheme(.light)
        }
        .windowResizability(.contentSize)
        .commandsRemoved()

        Window("Your week", id: "dashboard") {
            DashboardWindow()
                .environmentObject(coordinator)
                .preferredColorScheme(.light)
        }
        .defaultSize(width: DashboardMetrics.minWidth, height: DashboardMetrics.minHeight)
        .commandsRemoved()
    }
}

/// Opens a window when the Dock icon is clicked and nothing is open.
/// Lives on the menu bar label for the same reason the launch router does:
/// it is the only view guaranteed to be rendered.
private struct DockReopenHandler: ViewModifier {
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content.onReceive(
            NotificationCenter.default.publisher(for: .shipToScrollReopen)
        ) { _ in
            openWindow(id: "settings")
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}

/// Decides what happens on launch: onboarding the first time, straight to
/// the menu bar afterwards. Also honours `--dashboard` for development.
///
/// This hangs off the menu bar *label*, not off a window. With a
/// `MenuBarExtra` as the first scene, macOS 14 does not open `Window` scenes
/// by itself, so hanging the decision off a window meant it never ran and
/// the app launched with nothing on screen at all. The label is the one view
/// guaranteed to be rendered at launch, because it is the menu bar item.
private struct LaunchRouter: ViewModifier {
    @ObservedObject var coordinator: Coordinator
    @ObservedObject var license: LicenseManager
    @Environment(\.openWindow) private var openWindow
    /// The label can be rebuilt whenever the countdown changes, so the
    /// launch decision has to happen exactly once.
    @State private var hasRouted = false

    func body(content: Content) -> some View {
        content.onAppear {
            guard !hasRouted else { return }
            hasRouted = true
            if CommandLine.arguments.contains("--dashboard") {
                openWindow(id: "dashboard")
                closeOnboarding()
                return
            }

            if coordinator.store.state.hasFinishedOnboarding {
                // Nothing to show: become a menu bar app and get to work.
                closeOnboarding()
                DockIcon.apply(show: coordinator.store.state.showDockIcon)

                license.refresh()
                if license.status.allowsUse {
                    coordinator.start()
                    // A quiet re-check in the background; failure is ignored
                    // so being offline never locks anyone out.
                    Task { await license.recheck() }
                } else {
                    openWindow(id: "license")
                    closeWindows(keeping: "license")
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                }
            } else {
                // First launch: show onboarding and give it a Dock icon so
                // it can take focus like a normal window.
                NSApp.setActivationPolicy(.regular)
                openWindow(id: "onboarding")
                closeWindows(keeping: "onboarding")
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }

    private func closeOnboarding() {
        closeWindows(keeping: nil)
    }

    /// Closes every app window except the one named.
    ///
    /// SwiftUI on macOS 14 materialises *every* `Window` scene at launch, so
    /// without this the user gets the dashboard and Settings sitting behind
    /// onboarding on first run. Closing them is safe: `openWindow(id:)`
    /// brings a closed Window scene back on demand.
    private func closeWindows(keeping keeper: String?) {
        DispatchQueue.main.async {
            for window in NSApp.windows {
                guard let id = window.identifier?.rawValue else { continue }
                // Leave the menu bar panel and any system window alone.
                guard ["onboarding", "settings", "dashboard", "license"]
                    .contains(where: { id.contains($0) }) else { continue }
                if let keeper, id.contains(keeper) { continue }
                window.close()
            }
        }
    }
}

extension Notification.Name {
    /// Sent when the Dock icon is clicked and there is no window to raise.
    static let shipToScrollReopen = Notification.Name("com.shiptoscroll.reopen")
}

/// The small things SwiftUI's App has no hook for.
final class AppDelegate: NSObject, NSApplicationDelegate {

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Deliberately does NOT touch the activation policy. SwiftUI renders
        // scenes before this runs, so setting it here overwrote whatever
        // LaunchRouter had already decided. The policy has exactly one
        // owner: DockIcon, driven by the setting.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.didFinishLaunching = true
        }
    }

    /// A menu bar app must not quit when its last window closes: closing
    /// Settings is not quitting.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// Clicking the Dock icon with no window open would otherwise do nothing
    /// at all, which feels broken.
    ///
    /// macOS also sends this during launch, so it must never *create* a
    /// window: doing that once opened the dashboard and Settings behind the
    /// onboarding screen. It only raises one that already exists, and asks
    /// for Settings when there is none.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        guard !hasVisibleWindows else { return true }
        guard didFinishLaunching else { return true }

        if let window = NSApp.windows.first(where: { $0.canBecomeMain && $0.isExcludedFromWindowsMenu == false }) {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return true
        }
        NotificationCenter.default.post(name: .shipToScrollReopen, object: nil)
        return true
    }

    /// False until the app has settled, so a reopen event delivered during
    /// launch cannot open anything.
    private var didFinishLaunching = false
}

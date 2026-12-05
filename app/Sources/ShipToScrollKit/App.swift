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
        // The licence manager reads the same store the coordinator does, so
        // the trial clock starts from the first launch already recorded.
        _license = StateObject(wrappedValue: LicenseManager(store: Store()))
    }

    public var body: some Scene {
        // The menu bar itself. `.menuBarExtraStyle(.window)` gives us a panel
        // we can lay out freely rather than a list of menu items.
        MenuBarExtra {
            MenuBarView(coordinator: coordinator)
        } label: {
            MenuBarLabel(coordinator: coordinator)
                .modifier(LaunchRouter(coordinator: coordinator, license: license))
                .modifier(DockReopenHandler())
        }
        .menuBarExtraStyle(.window)

        Window("ShipToScroll", id: "onboarding") {
            OnboardingWindow()
                .environmentObject(coordinator)
        }
        .windowResizability(.contentSize)
        .commandsRemoved()

        Window("Licence", id: "license") {
            LicenseWindow(license: license)
        }
        .windowResizability(.contentSize)
        .commandsRemoved()

        Window("Settings", id: "settings") {
            SettingsWindow(coordinator: coordinator)
        }
        .windowResizability(.contentSize)
        .commandsRemoved()

        Window("Your week", id: "dashboard") {
            DashboardWindow()
                .environmentObject(coordinator)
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
            openWindow(id: "dashboard")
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
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                }
            } else {
                // First launch: show onboarding and give it a Dock icon so
                // it can take focus like a normal window.
                NSApp.setActivationPolicy(.regular)
                openWindow(id: "onboarding")
                NSApp.activate(ignoringOtherApps: true)
            }
        }
    }

    private func closeOnboarding() {
        DispatchQueue.main.async {
            NSApp.windows
                .first { $0.identifier?.rawValue.contains("onboarding") == true }?
                .close()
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
        // Activation policy is set by LaunchRouter once it knows whether
        // onboarding is needed; starting as .accessory avoids a Dock icon
        // flashing up for returning users.
        NSApp.setActivationPolicy(.accessory)
    }

    /// A menu bar app must not quit when its last window closes: closing
    /// Settings is not quitting.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// Clicking the Dock icon with no windows open would otherwise do
    /// nothing at all, which feels broken. Bring back whatever window the
    /// app last had, or open the dashboard.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        guard !hasVisibleWindows else { return true }
        if let window = NSApp.windows.first(where: { $0.canBecomeMain }) {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return true
        }
        // No window exists yet. Only SwiftUI can open a Window scene, so
        // post and let the menu bar label (which is always rendered) do it.
        NotificationCenter.default.post(name: .shipToScrollReopen, object: nil)
        return true
    }
}

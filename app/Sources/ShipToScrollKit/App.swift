import SwiftUI
import AppKit

/// Entry point. For now the app is the onboarding window and nothing else;
/// the MenuBarExtra and the vault come next, at which point this file decides
/// between showing onboarding and going straight to the menu bar.
public struct ShipToScrollApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    public init() {
        // Instrument Serif and JetBrains Mono ship inside the app bundle and
        // have to be registered before any view asks for them.
        Fonts.registerBundledFonts()
    }

    public var body: some Scene {
        Window("ShipToScroll", id: "onboarding") {
            OnboardingWindow()
                .modifier(LaunchRouter())
        }
        // The window is a fixed 760x640, so it should not be resizable and
        // should not get the usual New Window / zoom commands.
        .windowResizability(.contentSize)
        .commandsRemoved()

        // The dashboard (CLAUDE.md 5.3). It opens from the menu bar later;
        // for now `make dash-run` launches straight into it.
        Window("Your week", id: "dashboard") {
            DashboardWindow()
        }
        .defaultSize(width: DashboardMetrics.minWidth, height: DashboardMetrics.minHeight)
        .commandsRemoved()
    }
}

/// Lets a developer launch the app straight into the dashboard with
/// `ShipToScroll --dashboard`, instead of clicking through onboarding every
/// time. With no flag it does nothing at all.
private struct LaunchRouter: ViewModifier {
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content.onAppear {
            guard CommandLine.arguments.contains("--dashboard") else { return }
            openWindow(id: "dashboard")
            // Close onboarding on the next pass, once the other window exists,
            // so the app is never left with no windows at all.
            DispatchQueue.main.async {
                NSApp.windows.first { $0.identifier?.rawValue.contains("onboarding") == true }?.close()
            }
        }
    }
}

/// Small delegate for the things SwiftUI's App has no hook for: bringing the
/// window to the front on launch, and quitting when it closes.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

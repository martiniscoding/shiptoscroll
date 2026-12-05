import SwiftUI
import AppKit

/// The onboarding window: one step on screen at a time, with a shared footer
/// underneath. Only the body of the step changes between screens, so spacing
/// and the footer stay identical throughout.
struct OnboardingWindow: View {
    @StateObject private var model: OnboardingModel

    /// `initialStep` only exists so the snapshot tool can open the window on
    /// a given step; the app always starts at 1.
    init(initialStep: Int = 1) {
        let model = OnboardingModel()
        model.step = initialStep
        // `--step N` opens straight onto a step, so a screen in the middle of
        // the flow can be looked at without clicking through every time.
        // Development only; the app never passes it.
        if let index = CommandLine.arguments.firstIndex(of: "--step"),
           index + 1 < CommandLine.arguments.count,
           let step = Int(CommandLine.arguments[index + 1]),
           (1...OnboardingModel.totalSteps).contains(step) {
            model.step = step
        }
        _model = StateObject(wrappedValue: model)
    }

    var body: some View {
        VStack(spacing: 0) {
            step
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(Token.surface)

            // The first and last steps are full-bleed: the painting runs to
            // the bottom of the window and each carries its own buttons and
            // progress, so the shared footer would cut the artwork off.
            if !isFullBleed {
                CardDivider()
                footer
            }
        }
        .frame(width: Metrics.windowWidth, height: Metrics.windowHeight)
        .background(Token.surface)
        .environmentObject(model)
        // Finds the NSWindow behind this view and tidies it up (see below).
        .background(WindowConfigurator())
        // Replace the sample lists with what is really on this Mac: the
        // installed coding apps, the installed browsers and the git repos
        // under the code folder.
        .task { model.scanThisMac() }
    }

    private var isFullBleed: Bool {
        model.step == 1 || model.step == OnboardingModel.totalSteps
    }

    /// `@ViewBuilder` lets this switch return seven different view types.
    @ViewBuilder
    private var step: some View {
        switch model.step {
        case 1: Step1Welcome()
        case 2: Step2WhatToLock()
        case 3: Step3HowYouEarn()
        case 4: Step4ProblemSolving()
        case 5: Step5YourRules()
        case 6: Step6Permissions()
        default: Step7Ready()
        }
    }

    // MARK: Footer

    /// Steps 2 to 6: dashes, "Step X of 7", Back, and Continue.
    private var footer: some View {
        HStack(spacing: 16) {
            ProgressDashes(current: model.step, total: OnboardingModel.totalSteps)

            Text("Step \(model.step) of \(OnboardingModel.totalSteps)")
                .font(.system(size: 13))
                .foregroundStyle(Token.muted)

            Spacer()

            SecondaryButton(title: "Back") { model.back() }

            // Step 4 is the only skippable one (CLAUDE.md 5.1).
            if model.step == 4 {
                LinkButton(title: "Skip", underlined: false) { model.next() }
                    .padding(.horizontal, 4)
            }

            PrimaryButton(title: "Continue") { model.next() }
        }
        .padding(.horizontal, Metrics.gutter)
        .frame(height: 72)
        .background(Token.surface)
    }
}

/// A zero-size view whose only job is to reach the `NSWindow` that SwiftUI
/// created for us. SwiftUI has no API for the traffic-light strip or a fixed
/// window size, so we set those on AppKit directly: no title text, a
/// transparent title bar tinted with `sky`, and no resize control.
private struct WindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        // The view has no window yet inside makeNSView, so configure on the
        // next run-loop pass, once it has been added to the hierarchy.
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.title = ""
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.backgroundColor = NSColor(Token.sky)
            window.isMovableByWindowBackground = true
            window.styleMask.remove(.resizable)
            window.standardWindowButton(.zoomButton)?.isEnabled = false
            window.center()
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

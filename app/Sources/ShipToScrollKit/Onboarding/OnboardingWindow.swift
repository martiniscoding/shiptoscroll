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
        _model = StateObject(wrappedValue: model)
    }

    var body: some View {
        VStack(spacing: 0) {
            step
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(Token.surface)

            CardDivider()
            footer
        }
        .frame(width: Metrics.windowWidth, height: Metrics.windowHeight)
        .background(Token.surface)
        .environmentObject(model)
        // Finds the NSWindow behind this view and tidies it up (see below).
        .background(WindowConfigurator())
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

    /// Step 1 is the cover of the flow: it carries its own buttons, so the
    /// footer shows nothing but centred progress. Steps 2 to 7 get the full
    /// bar: dashes, "Step X of 7", Back, and Continue.
    private var footer: some View {
        ZStack {
            if model.step == 1 {
                ProgressDashes(current: 1, total: OnboardingModel.totalSteps)
            } else {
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

                    if model.step < OnboardingModel.totalSteps {
                        PrimaryButton(title: "Continue") { model.next() }
                    } else {
                        PrimaryButton(title: "Finish") { finish() }
                    }
                }
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .frame(height: 72)
        .background(Token.surface)
    }

    /// Onboarding is the only window in this build, so finishing closes it.
    /// Once the menu bar app exists this hands over to it instead.
    private func finish() {
        NSApp.keyWindow?.close()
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

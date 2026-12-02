import SwiftUI

/// Renders one onboarding step at its real size, for the dev tool that
/// snapshots the screens to PNG (`make shots`). The app itself never uses
/// this; it exists so the designs can be checked without launching anything.
public struct OnboardingPreview: View {
    private let step: Int

    public init(step: Int) {
        self.step = step
    }

    public var body: some View {
        OnboardingWindow(initialStep: step)
            .frame(width: Metrics.windowWidth, height: Metrics.windowHeight)
    }
}

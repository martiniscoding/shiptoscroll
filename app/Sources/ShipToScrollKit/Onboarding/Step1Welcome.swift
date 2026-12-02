import SwiftUI

/// Step 1: the cover. Calm lamb, the tagline, what the app does in three
/// words each, and the two ways in (trial or an existing license).
struct Step1Welcome: View {
    @EnvironmentObject private var model: OnboardingModel

    private let promises: [(icon: String, label: String)] = [
        ("lock", "Lock your distractions"),
        ("chevron.left.forwardslash.chevron.right", "Code and push"),
        ("timer", "Earn scroll time"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            BrandLockup(iconSize: 104)

            Text("Your feed can wait.\nShip first.")
                .font(Fonts.display(44))
                .foregroundStyle(Token.ink)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                // Without this the two lines collapse into one and the
                // second is truncated away.
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 20)

            Text("ShipToScroll keeps your distractions locked until you've done some real work.")
                .font(.system(size: 13.5))
                .foregroundStyle(Token.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
                .padding(.top, 10)

            HStack(spacing: 14) {
                ForEach(promises, id: \.label) { promise in
                    VStack(spacing: 8) {
                        Image(systemName: promise.icon)
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(Token.accent)
                        Text(promise.label)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Token.ink)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(RoundedRectangle(cornerRadius: Metrics.cardRadius).fill(Token.skyTint))
                    .overlay(
                        RoundedRectangle(cornerRadius: Metrics.cardRadius)
                            .stroke(Token.line, lineWidth: 1)
                    )
                }
            }
            .padding(.top, 26)

            PrimaryButton(title: "Start 7-day free trial") { model.next() }
                .padding(.top, 26)

            Text("No card needed.")
                .font(.system(size: 12.5))
                .foregroundStyle(Token.muted)
                .padding(.top, 10)

            LinkButton(title: "I have a license key") {
                // The license screen arrives with the licensing work; for now
                // it just moves on, so the flow can be walked end to end.
                model.next()
            }
            .padding(.top, 8)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Metrics.gutter + 20)
        .padding(.vertical, 22)
    }
}

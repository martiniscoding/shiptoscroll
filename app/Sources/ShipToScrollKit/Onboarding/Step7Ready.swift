import SwiftUI
import AppKit

/// Step 7: done. The painting celebrates, the vault already holds the
/// welcome bonus, and the right column reads back every choice so nothing
/// about the next hour is a surprise.
struct Step7Ready: View {
    @EnvironmentObject private var coordinator: Coordinator
    @EnvironmentObject private var model: OnboardingModel

    var body: some View {
        HStack(spacing: 0) {
            ArtPanel(crop: .trailing) {
                // Over the painting, under the card: the lamb sits a little
                // below the middle, where the water starts.
                ZStack {
                    Confetti()
                    LambView(mood: .celebrating, height: 124)
                        .offset(y: 56)
                }
            } overlay: {
                VaultCard(
                    time: model.welcomeBonusText,
                    fill: 0.2,
                    rows: [(label: "Welcome bonus", amount: "+15")]
                )
            }

            content
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(Token.accent)
                Text("All set")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(Token.accent)
            }

            Text("You're set up.\nGo ship something.")
                .font(Fonts.display(40))
                .foregroundStyle(Token.ink)
                .lineSpacing(1)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)

            Text("Here's what you chose. You can change any of it later in Settings.")
                .font(.system(size: 12.5))
                .foregroundStyle(Token.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)

            Card {
                summaryRow("lock", "Locked", model.lockedSummary)
                CardDivider()
                summaryRow("chevron.left.forwardslash.chevron.right", "Earning from", model.earningSummary)
                CardDivider()
                summaryRow("timer", "Your rules", model.rulesSummary)
            }
            .padding(.top, 16)

            menuBarHint
                .padding(.top, 16)

            Spacer(minLength: 12)

            HStack(spacing: 10) {
                PrimaryButton(title: "Finish") { finish() }
                SecondaryButton(title: "Try it: open x.com") {
                    // Opens the real site. Once blocking is in, the tab lands
                    // on shiptoscroll.com/locked instead, which is the point.
                    if let url = URL(string: "https://x.com") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }

            HStack(spacing: 14) {
                ProgressDashes(current: 7, total: OnboardingModel.totalSteps)
                Text("Step 7 of 7")
                    .font(.system(size: 12))
                    .foregroundStyle(Token.muted)
            }
            .padding(.top, 16)
        }
        .padding(.horizontal, 28)
        .padding(.top, 26)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func summaryRow(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Token.accent)
                .frame(width: 16)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Token.ink)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Token.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    /// A little mock of the menu bar, so the user knows where the app went.
    private var menuBarHint: some View {
        HStack(alignment: .center, spacing: 12) {
            HStack(spacing: 6) {
                Capsule().fill(Token.line).frame(width: 14, height: 5)
                Capsule().fill(Token.line).frame(width: 10, height: 5)

                HStack(spacing: 4) {
                    AppIconView(size: 13)
                    Text(model.welcomeBonusText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Token.ink)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5).fill(Token.surface))

                Capsule().fill(Token.line).frame(width: 12, height: 5)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(Token.sky))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Token.line, lineWidth: 1))

            Text("ShipToScroll lives in your menu bar. Click it anytime to see your vault.")
                .font(.system(size: 11.5))
                .foregroundStyle(Token.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func finish() {
        // Writes the two lists, the repos and the rules into the store,
        // gives the welcome bonus and starts the engine.
        coordinator.finishOnboarding(with: model)
        NSApp.keyWindow?.close()
    }
}

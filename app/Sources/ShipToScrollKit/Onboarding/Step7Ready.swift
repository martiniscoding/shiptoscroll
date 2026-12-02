import SwiftUI
import AppKit

/// Step 7: done. There is no screenshot for this one, so it follows
/// CLAUDE.md 5.1: celebrating lamb, the welcome bonus already in the vault,
/// and an invitation to watch the lock page do its thing.
struct Step7Ready: View {
    @EnvironmentObject private var model: OnboardingModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            Image("lamb-celebrating", bundle: .module)
                .resizable()
                .scaledToFit()
                .frame(height: 150)

            Text("You're set up.\nGo ship something.")
                .font(Fonts.display(40))
                .foregroundStyle(Token.ink)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .padding(.top, 18)

            // The welcome bonus: 15 minutes already in the vault, shown as a
            // countdown so the format is familiar before it ever runs down.
            VStack(spacing: 4) {
                Text(model.welcomeBonusText)
                    .font(Fonts.display(40))
                    .foregroundStyle(Token.accent)
                Text("Welcome bonus, already in your vault")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Token.muted)
            }
            .padding(.vertical, 18)
            .frame(maxWidth: 320)
            .background(RoundedRectangle(cornerRadius: Metrics.cardRadius).fill(Token.skyTint))
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.cardRadius)
                    .stroke(Token.line, lineWidth: 1)
            )
            .padding(.top, 22)

            SecondaryButton(title: "Try it: open x.com") {
                // Opens the real site. Once blocking is in, the tab lands on
                // shiptoscroll.com/locked instead, which is the point.
                if let url = URL(string: "https://x.com") {
                    NSWorkspace.shared.open(url)
                }
            }
            .padding(.top, 18)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Metrics.gutter + 20)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity)
    }
}

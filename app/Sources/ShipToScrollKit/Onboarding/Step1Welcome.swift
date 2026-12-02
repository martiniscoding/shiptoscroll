import SwiftUI

/// Step 1: the cover. The painting on the left carries a preview of a vault
/// mid-day, so the idea is visible before a word of it is read; the right
/// explains the loop in three stages and offers the trial.
struct Step1Welcome: View {
    @EnvironmentObject private var model: OnboardingModel

    /// Illustrative, not the user's data: nothing has been earned yet. These
    /// are the numbers from the designs, showing what a good day looks like.
    private let sampleRows = [
        (label: "Pushed to invoice-app", amount: "+15"),
        (label: "1h 28m in VS Code", amount: "+22"),
        (label: "Solved Two Sum", amount: "+15"),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ArtPanel(crop: .leading) {
                EmptyView()
            } overlay: {
                VaultCard(time: "52:00", caption: "Today", fill: 0.55, rows: sampleRows)
            }

            content
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Brand row: the app icon at reading size, with a greeting.
            HStack(spacing: 9) {
                AppIconView(size: 26)
                Text("Welcome to ShipToScroll")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(Token.ink)
            }

            Text("Your feed can wait.\nShip first.")
                .font(Fonts.display(40))
                .foregroundStyle(Token.ink)
                .lineSpacing(1)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)

            Text("Your distractions stay locked. Real work fills a vault of scroll time, and you spend it guilt-free.")
                .font(.system(size: 12.5))
                .foregroundStyle(Token.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)

            stages
                .padding(.top, 18)

            Spacer(minLength: 12)

            HStack(spacing: 16) {
                PrimaryButton(title: "Start 7-day free trial", wide: false) { model.next() }
                LinkButton(title: "I have a license key") {
                    // The license screen arrives with the licensing work.
                    model.next()
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "shield")
                    .font(.system(size: 11))
                    .foregroundStyle(Token.muted)
                Text("No card needed. Your code and browsing never leave this Mac.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Token.muted)
            }
            .padding(.top, 10)

            ProgressDashes(current: 1, total: OnboardingModel.totalSteps)
                .padding(.top, 14)
        }
        .padding(.horizontal, 28)
        .padding(.top, 26)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The three stages of the loop, down a connecting line.
    private var stages: some View {
        VStack(alignment: .leading, spacing: 0) {
            stage(symbol: "lock", filled: false, title: "Lock what pulls you away", isLast: false) {
                // Wraps if the window is ever narrower than the designs.
                FlowLayout(spacing: 6) {
                    ForEach(["X", "YouTube", "Instagram", "Any site or app"], id: \.self) { name in
                        Pill(text: name)
                    }
                }
            }

            stage(symbol: "chevron.left.forwardslash.chevron.right", filled: true,
                  title: "Fill your vault with real work", isLast: false) {
                HStack(spacing: 8) {
                    earnCard("Push code", "+15 min", highlighted: false)
                    earnCard("Write code", "+15 min / hour", highlighted: false)
                    earnCard("Solve problems", "+15 min / solve", highlighted: true)
                }
            }

            stage(symbol: "timer", filled: false, title: "Scroll guilt-free", isLast: true) {
                Text("Your vault only drains while a distraction is open. Empty vault, everything locks again.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Token.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// One stage: the badge and its connecting line on the left, the title
    /// and whatever belongs under it on the right.
    private func stage<Content: View>(
        symbol: String,
        filled: Bool,
        title: String,
        isLast: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                IconBadge(symbol: symbol, filled: filled)
                if !isLast {
                    // The line joining this badge to the next one.
                    Rectangle()
                        .fill(Token.line)
                        .frame(width: 1)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: 26)

            VStack(alignment: .leading, spacing: 7) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Token.ink)
                content()
            }
            .padding(.bottom, isLast ? 0 : 18)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func earnCard(_ title: String, _ detail: String, highlighted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(Token.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(detail)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Token.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(highlighted ? Token.skyTint : Token.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(highlighted ? Token.accent.opacity(0.35) : Token.line, lineWidth: 1)
        )
    }
}

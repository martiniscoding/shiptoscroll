import SwiftUI
import AppKit

/// Step 3: where vault time comes from. Repos are watched locally through
/// their reflogs and coding apps are matched by bundle ID, so the subtitle
/// can promise that no code leaves the Mac.
struct Step3HowYouEarn: View {
    @EnvironmentObject private var model: OnboardingModel

    private var repoCountText: String {
        let count = model.repos.count
        return "Found \(count) git \(count == 1 ? "repo" : "repos") in this folder."
    }

    var body: some View {
        StepBody(spacing: 18) {
            StepHeading(
                title: "How do you earn?",
                subtitle: "Pushes and active coding fill your vault. Your code never leaves this Mac."
            )

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    SectionLabel(text: "Repos to watch")
                    Spacer()
                    Text(model.codeFolder)
                        .font(Fonts.mono(12.5))
                        .foregroundStyle(Token.muted)
                    SecondaryButton(title: "Change folder") { chooseFolder() }
                }

                Card {
                    // The window is a fixed height, so a folder with a lot of
                    // repos has to scroll. Without this, twenty repos push
                    // the Back and Continue buttons off the bottom of the
                    // window and the step becomes a dead end.
                    ScrollView(.vertical) {
                        VStack(spacing: 0) {
                            // `enumerated` gives us the index so the last row
                            // can skip its divider.
                            ForEach(Array($model.repos.enumerated()), id: \.element.id) { index, $repo in
                                Button {
                                    repo.isOn.toggle()
                                } label: {
                                    HStack(spacing: 10) {
                                        CheckBox(isOn: repo.isOn)
                                        Text(repo.name)
                                            .font(Fonts.mono(13))
                                            .foregroundStyle(Token.ink)
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.horizontal, 14)
                                    .frame(height: 44)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                if index < model.repos.count - 1 { CardDivider() }
                            }
                        }
                    }
                    // Four rows and a hint of the fifth, so it is obvious
                    // there is more to scroll to.
                    .frame(height: min(CGFloat(model.repos.count) * 44, 198))
                    .scrollBounceBehavior(.basedOnSize)
                }

                HStack(spacing: 10) {
                    Text(repoCountText)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Token.muted)
                    Spacer()
                    if model.repos.count > 4 {
                        LinkButton(title: allSelected ? "Select none" : "Select all",
                                   underlined: false) { toggleAll() }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionLabel(text: "Coding apps")
                    Spacer()
                    Text("Found on your Mac")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Token.muted)
                }

                // Wraps to a second line once the chips outgrow the window.
                FlowLayout(spacing: 10) {
                    ForEach($model.codingApps) { $app in
                        CheckChip(title: app.name, isOn: $app.isOn, logo: app.logo)
                    }
                    DashedButton(title: "Add app…", capsule: true) {
                        // File picker arrives with the activity tracker.
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }

    /// Picks the folder to scan for git repos, then rescans.
    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath:
            NSString(string: model.codeFolder).expandingTildeInPath)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.codeFolder = url.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
        model.rescanRepos()
    }

    private var allSelected: Bool {
        !model.repos.isEmpty && model.repos.allSatisfy(\.isOn)
    }

    /// Tick or untick every repo at once. With a folder like ~/Documents
    /// holding twenty repos, doing it one at a time is tedious.
    private func toggleAll() {
        let turnOn = !allSelected
        for index in model.repos.indices { model.repos[index].isOn = turnOn }
    }

}

/// A plain left-to-right wrapping layout. SwiftUI has no built-in flow, and
/// the chip row needs to wrap when someone adds a sixth or seventh app.
struct FlowLayout: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

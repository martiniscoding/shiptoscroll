import SwiftUI
import AppKit

/// The dashboard window (CLAUDE.md 5.3): what you built, what you scrolled
/// and the ratio between them, for today, this week or this month.
///
/// Everything it draws comes out of `DashboardStats`, built from what the
/// store actually recorded. The window itself holds no logic beyond which
/// range is selected. With no store (the snapshot tool) it falls back to the
/// sample data the design was drawn against.
struct DashboardWindow: View {
    @EnvironmentObject private var coordinator: Coordinator
    @State private var range: DashboardStats.Range
    /// Set while the delete confirmation is up.
    @State private var confirmingDelete = false

    init(range: DashboardStats.Range = .week) {
        _range = State(initialValue: range)
    }

    private var stats: DashboardStats { .from(store: coordinator.store, range: range) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            summaryGrid
            lowerSection
            footer
        }
        .padding(.horizontal, 24)
        .padding(.top, 18)
        .padding(.bottom, 16)
        .frame(minWidth: DashboardMetrics.minWidth, minHeight: DashboardMetrics.minHeight)
        .background(Token.sky)
        .background(DashboardWindowConfigurator())
        .alert("Delete all history?", isPresented: $confirmingDelete) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { deleteHistory() }
        } message: {
            Text("Every push, coding session and scroll we have stored on this Mac is removed. Your vault, rules and blocked lists stay as they are.")
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(stats.range.title)
                    .font(Fonts.display(32))
                    .foregroundStyle(Token.ink)
                Text(stats.dateRange)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Token.muted)
            }

            Spacer()

            RangePicker(selection: $range)

            ShareButton(title: stats.range.shareTitle) { shareCard() }
        }
    }

    // MARK: Cards

    /// The ship ratio on the left, two rows of three stat cards on the right.
    /// The ratio card is as tall as both rows together, which is why this is
    /// an HStack of columns rather than a grid.
    private var summaryGrid: some View {
        HStack(alignment: .top, spacing: 14) {
            ShipRatioCard(stats: stats)
                .frame(width: 310, height: DashboardMetrics.gridHeight)

            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    StatCard(
                        caption: "Built",
                        value: Format.duration(stats.builtSeconds),
                        note: stats.builtDelta.map { "\(Format.signedDuration($0)) vs \(stats.range.previousLabel)" },
                        swatch: Token.accent
                    )
                    StatCard(
                        caption: "Scrolled",
                        value: Format.duration(stats.scrolledSeconds),
                        note: stats.scrolledDelta.map { "\(Format.signedDuration($0)) vs \(stats.range.previousLabel)" },
                        swatch: Token.amber
                    )
                    StatCard(
                        caption: "Streak",
                        value: "\(stats.streakDays) days",
                        note: stats.bestDay.map { "Best day: \($0)" }
                    )
                }

                HStack(spacing: 14) {
                    StatCard(
                        caption: "Pushes",
                        value: "\(stats.pushes)",
                        note: "Across \(stats.repoCount) repo\(stats.repoCount == 1 ? "" : "s")"
                    )
                    StatCard(
                        caption: "Problems solved",
                        value: "\(stats.problemsSolved)",
                        note: stats.solvedDetail
                    )
                    StatCard(
                        caption: "The lamb said \u{201C}meh\u{201D}",
                        value: "\(stats.mehCount) times",
                        note: "Blocked visits while locked"
                    )
                }
            }
            .frame(height: DashboardMetrics.gridHeight)
        }
    }

    // MARK: Chart and sources

    private var lowerSection: some View {
        HStack(alignment: .top, spacing: 14) {
            Panel {
                VStack(alignment: .leading, spacing: 0) {
                    BuiltVsScrolledChart(days: stats.days, unit: stats.range.chartUnit)
                        .frame(maxHeight: .infinity)

                    Text("Vault \(rangeWord): earned \(Format.duration(stats.earnedSeconds)), spent \(Format.duration(stats.spentSeconds)).")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Token.muted)
                        .padding(.top, 14)
                }
            }

            VStack(spacing: 14) {
                SourceList(
                    title: "Where you built",
                    sources: stats.built,
                    tint: Token.accent,
                    emptyText: "Nothing yet. Code, push or solve a problem."
                )
                SourceList(
                    title: "Where you scrolled",
                    sources: stats.scrolled,
                    tint: Token.amber,
                    emptyText: "Nothing yet. The vault is untouched."
                )
                Spacer(minLength: 0)
            }
            .frame(width: 310)
        }
        .frame(maxHeight: .infinity)
    }

    /// "today" / "this week" / "this month" for the line under the chart.
    private var rangeWord: String {
        stats.range == .today ? "today" : stats.range.title.lowercased()
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 8) {
            Image(systemName: "shield")
                .font(.system(size: 11.5))
                .foregroundStyle(Token.muted)
            Text("Stored only on this Mac. Keeps the last 90 days.")
                .font(.system(size: 11.5))
                .foregroundStyle(Token.muted)

            Spacer()

            LinkButton(title: "Export data") { exportData() }
            LinkButton(title: "Delete history") { confirmingDelete = true }
                .padding(.leading, 14)
        }
    }

    // MARK: Actions
    //
    // Three stubs. They are wired up when StatsStore and the share card land;
    // until then they are deliberately inert rather than half working.

    private func shareCard() {}

    private func exportData() {}

    private func deleteHistory() {}
}

/// The dashboard is resizable, unlike onboarding, so these are the floor
/// rather than a fixed size.
enum DashboardMetrics {
    static let minWidth: CGFloat = 1120
    static let minHeight: CGFloat = 800
    /// Height of the ship-ratio card and the two rows of stat cards beside it.
    static let gridHeight: CGFloat = 214
}

/// A filled accent button with the share glyph, as in the design. Close to
/// `PrimaryButton` but with an icon, which that one has no room for.
private struct ShareButton: View {
    let title: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: Metrics.buttonRadius)
                    .fill(hovering ? Token.accentHover : Token.accent)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .padding(.leading, 10)
    }
}

/// Same trick as onboarding's configurator: reaches the real NSWindow to set
/// the things SwiftUI cannot. Here the title stays ("Your week" in the design
/// sits in the title bar), but the bar is tinted to match the background.
private struct DashboardWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.titlebarAppearsTransparent = true
            window.backgroundColor = NSColor(Token.sky)
            window.center()
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

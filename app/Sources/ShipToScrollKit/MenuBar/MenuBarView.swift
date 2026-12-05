import SwiftUI

/// The menu bar dropdown (CLAUDE.md section 5.2), about 360 wide.
///
/// Two faces of the same panel. Locked: a big serif "Locked" and what it
/// would take to change that. Unlocked: the countdown, and where today's
/// time came from.
struct MenuBarView: View {
    @ObservedObject var coordinator: Coordinator
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if coordinator.isLocked {
                LockedPanel(coordinator: coordinator)
            } else {
                UnlockedPanel(coordinator: coordinator)
            }

            Divider().overlay(Token.line)

            FooterRow(coordinator: coordinator, openWindow: openWindow)
        }
        .frame(width: 360)
        .background(Token.sky)
    }
}

// MARK: Locked

private struct LockedPanel: View {
    @ObservedObject var coordinator: Coordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Locked")
                    .font(Fonts.display(40))
                    .foregroundStyle(Token.ink)
                Spacer()
                LambView(mood: .unimpressed, height: 44)
            }

            Text("Ship a feature or solve a problem to fill your vault.")
                .font(.system(size: 12))
                .foregroundStyle(Token.muted)
                .fixedSize(horizontal: false, vertical: true)

            // The hint is a command, so it is the one monospace thing here.
            HStack(spacing: 6) {
                Text("git push")
                    .font(Fonts.mono(12, weight: .medium))
                    .foregroundStyle(Token.accent)
                Text("or open a problem page")
                    .font(.system(size: 12))
                    .foregroundStyle(Token.muted)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Token.skyTint)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.buttonRadius))

            StatsRow(coordinator: coordinator)

            if coordinator.passesLeft > 0 {
                HStack {
                    Text("^[\(coordinator.passesLeft) emergency pass](inflect: true) left")
                        .font(.system(size: 11))
                        .foregroundStyle(Token.muted)
                    Spacer()
                    Button("Use a pass") { coordinator.useEmergencyPass() }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Token.accent)
                }
            } else {
                Text("No emergency passes left this month.")
                    .font(.system(size: 11))
                    .foregroundStyle(Token.muted)
            }
        }
        .padding(16)
    }
}

// MARK: Unlocked

private struct UnlockedPanel: View {
    @ObservedObject var coordinator: Coordinator

    /// The countdown, mm:ss, in the serif face.
    private var countdown: String {
        let total = coordinator.secondsLeft
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(countdown)
                    .font(Fonts.display(40))
                    .foregroundStyle(Token.ink)
                    .monospacedDigit()
                Spacer()
                LambView(mood: .calm, height: 44)
            }

            Text(coordinator.drainingFrom.map { "Draining while \($0) is open." }
                 ?? "The timer only runs while a blocked site is open.")
                .font(.system(size: 12))
                .foregroundStyle(Token.muted)
                .fixedSize(horizontal: false, vertical: true)

            if !coordinator.todaysEvents.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel(text: "Today")
                    ForEach(coordinator.todaysEvents.prefix(4)) { event in
                        HStack(spacing: 8) {
                            Text("+\(max(1, event.seconds / 60)) min")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Token.accent)
                                .frame(width: 52, alignment: .leading)
                            Text(event.label)
                                .font(.system(size: 11))
                                .foregroundStyle(Token.inkSoft)
                                .lineLimit(1)
                            Spacer()
                            Text(event.at, style: .time)
                                .font(.system(size: 10))
                                .foregroundStyle(Token.muted)
                        }
                    }
                }
            }

            StatsRow(coordinator: coordinator)

            Button("Lock now") { coordinator.lockNow() }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Token.accent)
        }
        .padding(16)
    }
}

// MARK: Shared pieces

/// Today's summary and the streak, shown in both states.
private struct StatsRow: View {
    @ObservedObject var coordinator: Coordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(coordinator.todaysSummary)
                .font(.system(size: 11))
                .foregroundStyle(Token.inkSoft)
            HStack(spacing: 10) {
                Label("^[\(coordinator.pushesToday) push](inflect: true) today",
                      systemImage: "arrow.up.circle")
                if coordinator.streak > 0 {
                    Label("^[\(coordinator.streak) day](inflect: true) streak",
                          systemImage: "flame")
                }
            }
            .font(.system(size: 11))
            .foregroundStyle(Token.muted)
            .labelStyle(.titleAndIcon)
        }
    }
}

private struct FooterRow: View {
    @ObservedObject var coordinator: Coordinator
    let openWindow: OpenWindowAction

    var body: some View {
        HStack(spacing: 14) {
            Button("Settings") { openWindow(id: "settings") }
            Button("Dashboard") { openWindow(id: "dashboard") }
            Spacer()
            Button("Quit") { QuitFriction.attemptQuit(coordinator: coordinator) }
        }
        .buttonStyle(.plain)
        .font(.system(size: 11))
        .foregroundStyle(Token.muted)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

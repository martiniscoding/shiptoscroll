import SwiftUI

/// Step 4: DSA practice. Skippable, because plenty of people never touch
/// LeetCode. Only public profile data is ever read, which the note repeats.
struct Step4ProblemSolving: View {
    @EnvironmentObject private var model: OnboardingModel
    @EnvironmentObject private var coordinator: Coordinator

    var body: some View {
        StepBody(spacing: 16) {
            StepHeading(
                title: "Solving problems counts too",
                subtitle: "Practising for interviews? Time on problems fills your vault, and every new problem you solve adds a bonus. Skip this if it's not for you."
            )

            // The master switch for problem-page time.
            Button {
                model.countProblemTime.toggle()
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Count time on problem pages")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Token.ink)
                        Text("LeetCode, HackerRank and Codeforces, at the same rate as coding")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Token.muted)
                    }
                    Spacer(minLength: 8)
                    CheckBox(isOn: model.countProblemTime)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: Metrics.cardRadius).fill(Token.skyTint))
                .overlay(
                    RoundedRectangle(cornerRadius: Metrics.cardRadius)
                        .stroke(Token.line, lineWidth: 1)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    SectionLabel(text: "Solve bonus")
                    Spacer()
                    Text("+15 min per new problem")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Token.accent)
                }

                Card {
                    profileRow(
                        service: "LeetCode",
                        logo: .mark(.leetcode),
                        placeholder: "Your username",
                        text: $model.leetCodeUsername,
                        state: model.leetCodeState
                    ) {
                        await model.connectLeetCode(using: coordinator.solves)
                    }
                    CardDivider()
                    profileRow(
                        service: "Codeforces",
                        logo: .mark(.codeforces),
                        placeholder: "Your handle",
                        text: $model.codeforcesHandle,
                        state: model.codeforcesState
                    ) {
                        await model.connectCodeforces(using: coordinator.solves)
                    }
                    CardDivider()
                    // HackerRank has no public way to check solved problems,
                    // so it earns time but never the bonus (CLAUDE.md 4.4).
                    HStack(spacing: 12) {
                        HStack(spacing: 9) {
                            LogoView(logo: .mark(.hackerrank), size: 20)
                            Text("HackerRank")
                                .font(.system(size: 14))
                                .foregroundStyle(Token.ink)
                        }
                        .frame(width: 140, alignment: .leading)
                        Text("Time counts. The solve bonus isn't available yet.")
                            .font(.system(size: 13))
                            .foregroundStyle(Token.muted)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 50)
                }

                Text("Each problem counts once, and bonus time counts toward your daily limit.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Token.muted)
            }

            NoteBox(text: "We only check your public profile for newly solved problems. We never ask for your password.")

            Spacer(minLength: 0)
        }
    }

    /// One service row: name, the field for the handle, and Connect.
    ///
    /// Connect checks the profile really exists before it is saved, so a
    /// typo is caught here rather than quietly never paying a bonus. Typing
    /// again clears the result, because the old answer no longer applies to
    /// the new name.
    private func profileRow(service: String,
                            logo: Logo,
                            placeholder: String,
                            text: Binding<String>,
                            state: OnboardingModel.ConnectState,
                            connect: @escaping () async -> Void) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 9) {
                LogoView(logo: logo, size: 20)
                Text(service)
                    .font(.system(size: 14))
                    .foregroundStyle(Token.ink)
            }
            .frame(width: 140, alignment: .leading)

            FieldBox(placeholder: placeholder, text: text)
                .onChange(of: text.wrappedValue) { _ in resetState(for: service) }

            if let message = state.message {
                HStack(spacing: 5) {
                    Image(systemName: state.isGood ? "checkmark.circle.fill" : "exclamationmark.circle")
                        .foregroundStyle(state.isGood ? Token.accent : Token.muted)
                    Text(message)
                        .font(.system(size: 12))
                        .foregroundStyle(state.isGood ? Token.accent : Token.muted)
                }
                .frame(width: 190, alignment: .leading)
            } else {
                SecondaryButton(title: state == .checking ? "Checking…" : "Connect") {
                    Task { await connect() }
                }
                .disabled(state == .checking || text.wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty)
                .frame(width: 190, alignment: .leading)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 58)
    }

    /// Editing the field invalidates whatever the last check said.
    private func resetState(for service: String) {
        if service == "LeetCode" { model.leetCodeState = .idle }
        else { model.codeforcesState = .idle }
    }
}

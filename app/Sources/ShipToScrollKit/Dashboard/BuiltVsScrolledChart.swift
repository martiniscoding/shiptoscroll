import SwiftUI

/// The grouped bar chart: for each day, one blue "built" bar and one amber
/// "scrolled" bar, with a flat axis at the bottom and two or three gridlines.
///
/// Drawn with plain SwiftUI shapes rather than the Charts framework: no new
/// dependency (CLAUDE.md 11), and it keeps the exact bar widths and the
/// rounded tops from the design.
struct BuiltVsScrolledChart: View {
    let days: [DashboardStats.Day]
    /// What one bar stands for: "by hour" today, "by day" this week.
    let unit: String

    /// The tallest value any bar has to show.
    private var peak: Int {
        max(1, days.flatMap { [$0.builtSeconds, $0.scrolledSeconds] }.max() ?? 1)
    }

    /// Where the top of the chart sits: a hair above the tallest bar, so the
    /// biggest day nearly fills the plot instead of floating halfway up it.
    private var axisTop: Int {
        Int(Double(peak) * 1.08)
    }

    /// Distance between gridlines, picked so there are never more than four.
    private var gridStep: Int {
        switch peak {
        case ..<(2 * 3600): return 30 * 60      // under 2h: every half hour
        case ..<(9 * 3600): return 2 * 3600     // a day of work: every 2 hours
        default: return 10 * 3600               // a month view: every 10 hours
        }
    }

    /// Gridline values from zero up to the last round time that still fits
    /// under the top of the chart.
    private var gridValues: [Int] {
        stride(from: 0, through: axisTop, by: gridStep).map { $0 }
    }

    /// The day with the most building: the one that gets the callout label.
    private var bestDayID: DashboardStats.Day.ID? {
        days.max(by: { $0.builtSeconds < $1.builtSeconds })?.id
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            plot
                .padding(.top, 14)
        }
    }

    // MARK: Pieces

    private var header: some View {
        HStack {
            Text("Built vs scrolled, \(unit)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Token.ink)

            Spacer()

            legendItem("Built", Token.accent)
            legendItem("Scrolled", Token.amber)
        }
    }

    private func legendItem(_ text: String, _ colour: Color) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(colour).frame(width: 9, height: 9)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(Token.muted)
        }
        .padding(.leading, 10)
    }

    /// The times down the left edge. Each one is placed at its own height
    /// rather than spread evenly, so a label always sits on its gridline.
    private func axisLabels(plotHeight: CGFloat) -> some View {
        ZStack(alignment: .topTrailing) {
            ForEach(gridValues, id: \.self) { value in
                Text(axisLabel(value))
                    .font(.system(size: 10.5))
                    .foregroundStyle(Token.muted)
                    // Half a line height up, so the text straddles its line.
                    .offset(y: y(for: value, in: plotHeight) - 6)
            }
        }
        .frame(width: 26, height: plotHeight, alignment: .topTrailing)
    }

    /// Distance from the top of the plot to a value's line.
    private func y(for seconds: Int, in plotHeight: CGFloat) -> CGFloat {
        plotHeight * (1 - CGFloat(seconds) / CGFloat(axisTop))
    }

    /// "0", "2h", "30m": round times only, so the axis stays quiet.
    private func axisLabel(_ seconds: Int) -> String {
        if seconds == 0 { return "0" }
        let minutes = seconds / 60
        return minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes)m"
    }

    private var plot: some View {
        GeometryReader { geo in
            // 22pt at the bottom is the day-label strip; the bars live above it.
            let labelStrip: CGFloat = 22
            let plotHeight = max(1, geo.size.height - labelStrip)

            HStack(alignment: .top, spacing: 8) {
                axisLabels(plotHeight: plotHeight)

                ZStack(alignment: .top) {
                    // Gridlines, one per round time. The baseline at zero is
                    // darker, because it is what the bars stand on.
                    ForEach(gridValues, id: \.self) { value in
                        Rectangle()
                            .fill(value == 0 ? Token.lineStrong : Token.line)
                            .frame(height: 1)
                            .offset(y: y(for: value, in: plotHeight))
                    }

                    // One column per day, each sharing the width equally.
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(days) { day in
                            column(for: day, plotHeight: plotHeight, labelStrip: labelStrip)
                        }
                    }
                }
            }
        }
    }

    private func column(for day: DashboardStats.Day, plotHeight: CGFloat, labelStrip: CGFloat) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                HStack(alignment: .bottom, spacing: 5) {
                    bar(seconds: day.builtSeconds, colour: Token.accent, plotHeight: plotHeight)
                    bar(seconds: day.scrolledSeconds, colour: Token.amber, plotHeight: plotHeight)
                }

                // The callout over the best day, e.g. "4h 06m".
                if day.id == bestDayID {
                    Text(Format.duration(day.builtSeconds))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Token.inkSoft)
                        .fixedSize()
                        .offset(y: -(height(day.builtSeconds, in: plotHeight) + 12))
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
            }
            .frame(height: plotHeight, alignment: .bottom)

            Text(day.label)
                .font(.system(size: 11))
                .foregroundStyle(Token.muted)
                .frame(height: labelStrip, alignment: .center)
        }
        .frame(maxWidth: .infinity)
    }

    private func bar(seconds: Int, colour: Color, plotHeight: CGFloat) -> some View {
        // Only the top corners are rounded, so the bar sits flat on the axis.
        UnevenRoundedRectangle(topLeadingRadius: 2, topTrailingRadius: 2)
            .fill(colour)
            .frame(width: 15, height: height(seconds, in: plotHeight))
    }

    /// Scales a duration to pixels. A value of zero draws nothing at all;
    /// anything above zero keeps a 2pt stub so a quiet day is still visible.
    private func height(_ seconds: Int, in plotHeight: CGFloat) -> CGFloat {
        guard seconds > 0 else { return 0 }
        return max(2, plotHeight * CGFloat(seconds) / CGFloat(axisTop))
    }
}

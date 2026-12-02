import SwiftUI

/// Renders the dashboard at its minimum size for the snapshot tool
/// (`make dash`). The app itself never uses this.
public struct DashboardPreview: View {
    private let range: DashboardStats.Range

    public init(range: String = "week") {
        self.range = DashboardStats.Range(rawValue: range) ?? .week
    }

    public var body: some View {
        DashboardWindow(range: range)
            .frame(width: DashboardMetrics.minWidth, height: DashboardMetrics.minHeight)
    }
}

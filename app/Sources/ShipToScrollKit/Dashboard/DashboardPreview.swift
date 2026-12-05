import SwiftUI

/// Renders the dashboard at its minimum size for the snapshot tool
/// (`make dash`). The app itself never uses this.
@MainActor
public struct DashboardPreview: View {
    private let range: DashboardStats.Range
    /// A coordinator over a throwaway store, so the window has the
    /// environment object it expects without touching the real one.
    @StateObject private var coordinator: Coordinator

    public init(range: String = "week") {
        self.range = DashboardStats.Range(rawValue: range) ?? .week
        let scratch = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("shiptoscroll-preview-\(UUID().uuidString).json")
        _coordinator = StateObject(wrappedValue: Coordinator(store: Store(url: scratch)))
    }

    public var body: some View {
        DashboardWindow(range: range)
            .environmentObject(coordinator)
            .frame(width: DashboardMetrics.minWidth, height: DashboardMetrics.minHeight)
    }
}

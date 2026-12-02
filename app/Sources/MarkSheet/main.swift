// Dev tool: draws every brand mark onto one PNG so the logos can be checked
// without launching the app. Run with `make marks`.
import AppKit
import SwiftUI
import ShipToScrollKit

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}

struct Sheet: View {
    // Pass mark names as extra arguments to render just those, large.
    var marks: [BrandMark] = BrandMark.allCases
    var size: CGFloat = 48

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(marks.chunked(into: 6).enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 14) {
                    ForEach(row, id: \.self) { mark in
                        VStack(spacing: 6) {
                            BrandMarkView(mark: mark, size: size)
                            Text(mark.rawValue)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                        .frame(width: size * 1.9)
                    }
                }
            }
        }
        .padding(20)
        .background(Color.white)
    }
}

// ImageRenderer is main-actor bound, so the whole job runs there.
@MainActor
func render() {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)

    // `MarkSheet out.png` draws the contact sheet.
    // `MarkSheet out.png step 3` draws onboarding step 3.
    // `MarkSheet out.png dash week` draws the dashboard.
    // `MarkSheet out.png leetcode twitch` draws those marks, large.
    let rest = Array(CommandLine.arguments.dropFirst(2))
    let renderer: ImageRenderer<AnyView>

    if rest.first == "step", let number = rest.dropFirst().first.flatMap(Int.init) {
        renderer = ImageRenderer(content: AnyView(OnboardingPreview(step: number)))
    } else if rest.first == "dash" {
        // `MarkSheet out.png dash week` draws the dashboard for that range.
        let range = rest.dropFirst().first ?? "week"
        renderer = ImageRenderer(content: AnyView(DashboardPreview(range: range)))
    } else {
        let wanted = rest.compactMap { BrandMark(rawValue: $0) }
        let sheet = wanted.isEmpty ? Sheet() : Sheet(marks: wanted, size: 160)
        renderer = ImageRenderer(content: AnyView(sheet))
    }
    renderer.scale = 2

    guard let image = renderer.nsImage,
          let tiff = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiff),
          let png = bitmap.representation(using: .png, properties: [:]) else {
        print("render failed")
        exit(1)
    }

    let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "marks.png"
    do {
        try png.write(to: URL(fileURLWithPath: out))
        print("wrote \(out)")
    } catch {
        print("write failed: \(error)")
        exit(1)
    }
    exit(0)
}

// Hop onto the main actor, then let the run loop turn once so AppKit is ready.
DispatchQueue.main.async { MainActor.assumeIsolated { render() } }
RunLoop.main.run()

import SwiftUI

// The small colourful marks shown beside each site, app and service in
// onboarding. The ones the website already draws (web/src/components/
// BrandLogo.astro and ToolLogo.astro) are ported here path for path, so the
// app and the site show the same logos.
//
// These are other companies' trademarks, used only to name their own service
// in a list the user is choosing from.

// MARK: - Paint

/// How one piece of a mark is coloured: a flat colour, or the radial blend
/// Instagram and Safari need.
enum MarkPaint {
    case solid(Color)
    case radial([Color], center: UnitPoint, radius: CGFloat)

    /// Wrapped in AnyShapeStyle so fill() takes either kind.
    func style(in size: CGSize) -> AnyShapeStyle {
        switch self {
        case .solid(let color):
            return AnyShapeStyle(color)
        case .radial(let colors, let center, let radius):
            return AnyShapeStyle(
                RadialGradient(
                    colors: colors,
                    center: center,
                    startRadius: 0,
                    endRadius: max(size.width, size.height) * radius
                )
            )
        }
    }
}

// MARK: - Elements

/// One drawn piece of a mark, in the mark's own 32x32 coordinate space.
struct MarkElement {
    enum Geometry {
        case path(String)                                   // SVG path data
        case rect(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)  // x, y, w, h, corner radius
        case circle(CGFloat, CGFloat, CGFloat)              // cx, cy, r
        case ellipse(CGFloat, CGFloat, CGFloat, CGFloat)    // cx, cy, rx, ry
        case symbol(String, CGFloat, CGFloat, CGFloat)      // SF Symbol name, size, cx, cy
    }

    var geometry: Geometry
    var fill: MarkPaint?
    var stroke: MarkPaint?
    var lineWidth: CGFloat = 0
    var opacity: Double = 1
    /// Lets a glyph drawn in its own coordinate space sit inside the badge.
    var transform: CGAffineTransform = .identity

    // Short constructors, so the mark table below stays readable.

    static func path(_ d: String, fill: Color, opacity: Double = 1, transform: CGAffineTransform = .identity) -> MarkElement {
        MarkElement(geometry: .path(d), fill: .solid(fill), opacity: opacity, transform: transform)
    }

    static func stroke(_ d: String, _ color: Color, _ width: CGFloat) -> MarkElement {
        MarkElement(geometry: .path(d), fill: nil, stroke: .solid(color), lineWidth: width)
    }

    static func badge(_ color: Color, radius: CGFloat = 7) -> MarkElement {
        MarkElement(geometry: .rect(0, 0, 32, 32, radius), fill: .solid(color))
    }

    static func badge(_ paint: MarkPaint, radius: CGFloat = 7) -> MarkElement {
        MarkElement(geometry: .rect(0, 0, 32, 32, radius), fill: paint)
    }

    static func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat = 0, fill: Color) -> MarkElement {
        MarkElement(geometry: .rect(x, y, w, h, r), fill: .solid(fill))
    }

    static func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, fill: Color) -> MarkElement {
        MarkElement(geometry: .circle(cx, cy, r), fill: .solid(fill))
    }

    static func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, fill: MarkPaint) -> MarkElement {
        MarkElement(geometry: .circle(cx, cy, r), fill: fill)
    }

    static func ring(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ color: Color, _ width: CGFloat) -> MarkElement {
        MarkElement(geometry: .circle(cx, cy, r), fill: nil, stroke: .solid(color), lineWidth: width)
    }

    static func symbol(_ name: String, _ size: CGFloat, _ color: Color, at point: CGPoint = CGPoint(x: 16, y: 16)) -> MarkElement {
        MarkElement(geometry: .symbol(name, size, point.x, point.y), fill: .solid(color))
    }

    /// Scales a glyph drawn in `source` coordinates so it fits `target`,
    /// keeping it centred. Used where a logo's official path is drawn in its
    /// own viewBox (X's is 1200x1227) and has to sit inside our 32x32 badge.
    static func fit(_ source: CGRect, into target: CGRect) -> CGAffineTransform {
        let scale = min(target.width / source.width, target.height / source.height)
        let tx = target.midX - source.midX * scale
        let ty = target.midY - source.midY * scale
        return CGAffineTransform(translationX: tx, y: ty).scaledBy(x: scale, y: scale)
    }
}

// MARK: - The marks

/// Every logo onboarding needs. All drawn in a 32x32 box.
public enum BrandMark: String, CaseIterable {
    // Websites
    case x, youtube, instagram, reddit, linkedin, facebook, netflix, twitch, hackerNews
    // Apps we close while locked
    case discord
    // Coding apps
    case vscode, cursor, xcode, terminal, warp
    // Problem sites
    case leetcode, codeforces, hackerrank
    // Browsers
    case safari, chrome, arc

    var elements: [MarkElement] {
        switch self {

        // The official X glyph, drawn in its own 1200x1227 box, dropped
        // into a black badge.
        case .x:
            return [
                .badge(Color(hex: 0x000000)),
                .path(
                    "M714.163 519.284 1160.89 0h-105.86L667.137 450.887 357.328 0H0l468.492 681.821L0 1226.37h105.866l409.625-476.152 327.181 476.152H1200L714.137 519.284h.026ZM569.165 687.828l-47.468-67.894-377.686-540.24h162.604l304.797 435.991 47.468 67.894 396.2 566.721H892.476L569.165 687.854v-.026Z",
                    fill: .white,
                    transform: MarkElement.fit(
                        CGRect(x: 0, y: 0, width: 1200, height: 1227),
                        into: CGRect(x: 8, y: 8, width: 16, height: 16)
                    )
                ),
            ]

        case .youtube:
            return [
                MarkElement(geometry: .rect(1, 6, 30, 20, 6), fill: .solid(Color(hex: 0xFF0000))),
                .path("M13.4 20.6 22 16l-8.6-4.6Z", fill: .white),
            ]

        case .instagram:
            return [
                .badge(
                    .radial(
                        [
                            Color(hex: 0xFFDD55), Color(hex: 0xFF7D3F), Color(hex: 0xF0366F),
                            Color(hex: 0xC32AA3), Color(hex: 0x5B51D8),
                        ],
                        center: UnitPoint(x: 0.28, y: 1.04),
                        radius: 1.3
                    ),
                    radius: 9
                ),
                MarkElement(
                    geometry: .rect(7.4, 7.4, 17.2, 17.2, 5.4),
                    fill: nil, stroke: .solid(.white), lineWidth: 2.1
                ),
                .ring(16, 16, 4.3, .white, 2.1),
                .circle(21.6, 10.4, 1.35, fill: .white),
            ]

        case .reddit:
            let orange = Color(hex: 0xFF4500)
            return [
                .circle(16, 16, 16, fill: orange),
                .stroke("M16 12.6 18.6 8.9", .white, 1.5),
                .circle(19.1, 8.4, 1.75, fill: .white),
                .circle(9.1, 17.9, 2.3, fill: .white),
                .circle(22.9, 17.9, 2.3, fill: .white),
                MarkElement(geometry: .ellipse(16, 18.4, 8, 5.9), fill: .solid(.white)),
                .circle(13.2, 17.9, 1.35, fill: orange),
                .circle(18.8, 17.9, 1.35, fill: orange),
                .stroke("M13 21.3Q16 23.7 19 21.3", orange, 1.25),
            ]

        case .linkedin:
            return [
                .badge(Color(hex: 0x0A66C2)),
                .circle(10.2, 10.1, 2.05, fill: .white),
                .rect(8.4, 13.4, 3.7, 10.4, 0.4, fill: .white),
                // The "n": a stem, then a shoulder that turns down.
                .path(
                    "M14.1 13.4h3.5v1.5c.7-1.1 1.9-1.8 3.6-1.8 2.6 0 4.4 1.7 4.4 4.9v5.8h-3.7v-5.2c0-1.4-.6-2.3-1.9-2.3-1.2 0-2.2.9-2.2 2.4v5.1h-3.7V13.4Z",
                    fill: .white
                ),
            ]

        case .facebook:
            return [
                .circle(16, 16, 16, fill: Color(hex: 0x1877F2)),
                .path(
                    "M22 16.06C22 12.71 19.31 10 16 10s-6 2.71-6 6.06c0 3.02 2.2 5.53 5.06 5.98v-4.23h-1.52v-1.75h1.52v-1.33c0-1.52.9-2.36 2.27-2.36.66 0 1.34.12 1.34.12v1.48h-.75c-.75 0-.98.47-.98.95v1.14h1.66l-.27 1.75h-1.39v4.23A6.04 6.04 0 0 0 22 16.06Z",
                    fill: .white,
                    transform: MarkElement.fit(
                        CGRect(x: 10, y: 10, width: 12, height: 12),
                        into: CGRect(x: 6.5, y: 6.5, width: 19, height: 19)
                    )
                ),
            ]

        case .netflix:
            let red = Color(hex: 0xE50914)
            return [
                .badge(Color(hex: 0x141414)),
                .path("M10 5h4.6l7.4 22H17.4L10 5Z", fill: red),
                .path("M10 5h3.6v22H10z", fill: red, opacity: 0.85),
                .path("M18.4 5H22v22h-3.6z", fill: red, opacity: 0.85),
            ]

        case .twitch:
            return [
                .badge(Color(hex: 0x9146FF)),
                .path("M9 6h15v11.5l-4 4h-3.4l-2.8 2.7h-2.4v-2.7H9V6Zm2 2v9.8h2.6v2.3l2.3-2.3h3.5l3.1-3V8H11Z", fill: .white),
                .path("M16 10.4h1.9v4.9H16zm4.1 0H22v4.9h-1.9z", fill: .white),
            ]

        case .hackerNews:
            // Y Combinator's orange square with the white Y.
            return [
                .badge(Color(hex: 0xFF6600), radius: 6),
                .stroke("M11 9 16 17.4 21 9", .white, 2.6),
                .stroke("M16 17.4V24", .white, 2.6),
            ]

        case .discord:
            return [
                .badge(Color(hex: 0x5865F2), radius: 9),
                .path(
                    "M22.9 10.3a15 15 0 0 0-3.6-1.1l-.5.9a13.8 13.8 0 0 0-5.6 0l-.5-.9a15 15 0 0 0-3.6 1.1c-2.3 3.4-2.9 6.7-2.6 10a15 15 0 0 0 4.5 2.3l.9-1.5c-.5-.2-1-.4-1.4-.7l.3-.3a10.7 10.7 0 0 0 9.1 0l.3.3c-.4.3-.9.5-1.4.7l.9 1.5a15 15 0 0 0 4.5-2.3c.4-3.9-.6-7.1-2.6-10ZM12.8 18.4c-.9 0-1.6-.8-1.6-1.8s.7-1.8 1.6-1.8 1.6.8 1.6 1.8-.7 1.8-1.6 1.8Zm6.4 0c-.9 0-1.6-.8-1.6-1.8s.7-1.8 1.6-1.8 1.6.8 1.6 1.8-.7 1.8-1.6 1.8Z",
                    fill: .white
                ),
            ]

        case .vscode:
            return [
                .badge(Color(hex: 0x0065A9)),
                .path(
                    "M24.2 5.6 20.4 4l-9 8.6-4.2-3.2-1.9 1.3 3.7 3.5-3.7 3.5 1.9 1.3 4.2-3.2 9 8.6 3.8-1.6V5.6Zm-3.4 4.7v11.4l-5.9-5.7 5.9-5.7Z",
                    fill: .white
                ),
            ]

        case .cursor:
            return [
                .path("M16 2.6 29 10v12L16 29.4 3 22V10Z", fill: Color(hex: 0x0F0F10), opacity: 0.9),
                .path("M16 2.6 29 10l-13 7.5Z", fill: Color(hex: 0x3A3A40)),
                .path("M3 10l13 7.5v11.9L3 22Z", fill: Color(hex: 0x6E6E78)),
                .path("M29 10v12l-13 7.4V17.5Z", fill: Color(hex: 0xB8B8C2), opacity: 0.75),
            ]

        case .xcode:
            // Stand-in: on a Mac with Xcode installed the real icon is used
            // instead (see Logo.app below).
            return [
                .badge(Color(hex: 0x1E6FE8)),
                .symbol("hammer.fill", 15, .white),
            ]

        case .terminal:
            return [
                .badge(Color(hex: 0x15202E)),
                .stroke("m8.5 11.5 4.5 4.5-4.5 4.5", Color(hex: 0x4ADE80), 2.4),
                .stroke("M16.5 21.5h7", Color(hex: 0x8FA3BF), 2.4),
            ]

        case .warp:
            return [
                .badge(Color(hex: 0x1B1D22)),
                .stroke("m8.5 11.5 4.5 4.5-4.5 4.5", Color(hex: 0xE0457B), 2.4),
                .stroke("M16.5 21.5h7", Color(hex: 0x8A8F9C), 2.4),
            ]

        case .leetcode:
            return [
                .badge(Color(hex: 0x1A1A1A)),
                .stroke("M19.6 8.4 12.2 16l7.4 7.6", Color(hex: 0xFFA116), 2.6),
                .stroke("M14.6 16h8.2", .white, 2.6),
                .stroke("M19.6 8.4 23 5.2", Color(hex: 0xB3B3B3), 2.6),
            ]

        case .codeforces:
            return [
                .rect(3, 12, 7, 15, 2, fill: Color(hex: 0xFFCC00)),
                .rect(12.5, 5, 7, 22, 2, fill: Color(hex: 0x2F8ED6)),
                .rect(22, 12, 7, 15, 2, fill: Color(hex: 0xE03A3E)),
            ]

        case .hackerrank:
            return [
                .path("M16 1.6 28.5 8.8v14.4L16 30.4 3.5 23.2V8.8Z", fill: Color(hex: 0x00EA64)),
                .stroke("M12.8 10.5V21.5", .white, 2.2),
                .stroke("M19.2 10.5V21.5", .white, 2.2),
                .stroke("M12.8 16h6.4", .white, 2.2),
            ]

        case .safari:
            return [
                .circle(16, 16, 15.5, fill: .radial(
                    [Color(hex: 0x4FC8F8), Color(hex: 0x0E79CE)],
                    center: UnitPoint(x: 0.5, y: 0.12),
                    radius: 0.95
                )),
                .circle(16, 16, 12.6, fill: .white),
                // The compass needle: red half pointing out, grey half back.
                .path("M16 16 22.8 9.2 19.4 19.4Z", fill: Color(hex: 0xF3483F)),
                .path("M16 16 9.2 22.8 12.6 12.6Z", fill: Color(hex: 0xDADCE0)),
            ]

        case .chrome:
            // Three 120-degree wedges around a blue core.
            return [
                .path("M16 16 3.01 8.5A15 15 0 0 1 28.99 8.5Z", fill: Color(hex: 0xEA4335)),
                .path("M16 16 28.99 8.5A15 15 0 0 1 16 31Z", fill: Color(hex: 0xFBBC05)),
                .path("M16 16 16 31A15 15 0 0 1 3.01 8.5Z", fill: Color(hex: 0x34A853)),
                .circle(16, 16, 7, fill: .white),
                .circle(16, 16, 5.6, fill: Color(hex: 0x4285F4)),
            ]

        case .arc:
            // Stand-in, as with Xcode: the real icon wins when Arc is here.
            return [
                .badge(
                    .radial(
                        [Color(hex: 0xFFC9D6), Color(hex: 0xC89BF0), Color(hex: 0x6E5BE8)],
                        center: UnitPoint(x: 0.25, y: 0.9),
                        radius: 1.2
                    ),
                    radius: 8
                ),
                .ring(16, 16, 7, .white, 2.6),
            ]
        }
    }
}

// MARK: - Drawing

/// Draws a `BrandMark` at whatever size it is given.
public struct BrandMarkView: View {
    let mark: BrandMark
    var size: CGFloat = 20

    public init(mark: BrandMark, size: CGFloat = 20) {
        self.mark = mark
        self.size = size
    }

    /// Every mark is authored in a 32x32 box.
    private let viewBox: CGFloat = 32

    public var body: some View {
        let scale = size / viewBox

        ZStack(alignment: .topLeading) {
            ForEach(Array(mark.elements.enumerated()), id: \.offset) { _, element in
                draw(element, scale: scale)
            }
        }
        .frame(width: size, height: size)
    }

    @ViewBuilder
    private func draw(_ element: MarkElement, scale: CGFloat) -> some View {
        let box = CGSize(width: size, height: size)

        switch element.geometry {
        case .symbol(let name, let symbolSize, let cx, let cy):
            // SF Symbols are text, not a path, so they are positioned rather
            // than drawn into the shared coordinate space.
            Image(systemName: name)
                .font(.system(size: symbolSize * scale, weight: .semibold))
                .foregroundStyle(element.fill?.style(in: box) ?? AnyShapeStyle(Color.clear))
                .position(x: cx * scale, y: cy * scale)

        default:
            let shape = ElementShape(geometry: element.geometry, scale: scale, transform: element.transform)
            ZStack {
                if let fill = element.fill {
                    shape.fill(fill.style(in: box))
                }
                if let stroke = element.stroke {
                    shape.stroke(
                        stroke.style(in: box),
                        style: StrokeStyle(lineWidth: element.lineWidth * scale, lineCap: .round, lineJoin: .round)
                    )
                }
            }
            .opacity(element.opacity)
        }
    }
}

/// Builds one element's path and scales it from the 32x32 authoring box to
/// whatever size the view is drawn at.
private struct ElementShape: Shape {
    let geometry: MarkElement.Geometry
    let scale: CGFloat
    let transform: CGAffineTransform

    func path(in rect: CGRect) -> Path {
        var path: Path

        switch geometry {
        case .path(let d):
            path = SVGPath.path(from: d)
        case .rect(let x, let y, let w, let h, let r):
            path = Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
        case .circle(let cx, let cy, let r):
            path = Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
        case .ellipse(let cx, let cy, let rx, let ry):
            path = Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
        case .symbol:
            path = Path()
        }

        // The glyph's own transform first, then the scale to the drawn size.
        return path
            .applying(transform)
            .applying(CGAffineTransform(scaleX: scale, y: scale))
    }
}

import SwiftUI

/// Turns an SVG `d` string into a SwiftUI `Path`.
///
/// The brand marks on the website are SVG, and copying their path data across
/// verbatim keeps the app and the site drawing the same logos. SwiftUI has no
/// SVG support of its own, so this walks the string and calls the matching
/// `Path` method for each command.
///
/// Supports M m L l H h V v C c S s Q q T t A a Z z, which covers everything
/// our marks use.
enum SVGPath {

    static func path(from d: String) -> Path {
        var path = Path()
        var scanner = Tokenizer(d)

        // Where the pen is, where the current subpath started, and the last
        // control point (S and T mirror it to make smooth curves).
        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        var lastCubicControl: CGPoint?
        var lastQuadControl: CGPoint?

        var command: Character = "M"

        while true {
            // A command letter, or another run of numbers that repeats the
            // previous command (SVG allows "L 1 2 3 4" to mean two lines).
            if let letter = scanner.nextCommand() {
                command = letter
            } else if !scanner.hasNumber {
                break
            }

            let relative = command.isLowercase
            // After a lone M, extra coordinate pairs are implicit L commands.
            let effective = command.lowercased().first ?? "m"

            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                relative ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
            }

            switch effective {
            case "m":
                guard let x = scanner.number(), let y = scanner.number() else { return path }
                current = point(x, y)
                subpathStart = current
                path.move(to: current)
                lastCubicControl = nil
                lastQuadControl = nil
                // Any further pairs are line segments.
                command = relative ? "l" : "L"

            case "l":
                guard let x = scanner.number(), let y = scanner.number() else { return path }
                current = point(x, y)
                path.addLine(to: current)
                lastCubicControl = nil
                lastQuadControl = nil

            case "h":
                guard let x = scanner.number() else { return path }
                current = CGPoint(x: relative ? current.x + x : x, y: current.y)
                path.addLine(to: current)
                lastCubicControl = nil
                lastQuadControl = nil

            case "v":
                guard let y = scanner.number() else { return path }
                current = CGPoint(x: current.x, y: relative ? current.y + y : y)
                path.addLine(to: current)
                lastCubicControl = nil
                lastQuadControl = nil

            case "c":
                guard let x1 = scanner.number(), let y1 = scanner.number(),
                      let x2 = scanner.number(), let y2 = scanner.number(),
                      let x = scanner.number(), let y = scanner.number() else { return path }
                let c1 = point(x1, y1), c2 = point(x2, y2)
                current = point(x, y)
                path.addCurve(to: current, control1: c1, control2: c2)
                lastCubicControl = c2
                lastQuadControl = nil

            case "s":
                // Smooth cubic: the first control point mirrors the last one.
                guard let x2 = scanner.number(), let y2 = scanner.number(),
                      let x = scanner.number(), let y = scanner.number() else { return path }
                let c1 = mirror(lastCubicControl, around: current)
                let c2 = point(x2, y2)
                current = point(x, y)
                path.addCurve(to: current, control1: c1, control2: c2)
                lastCubicControl = c2
                lastQuadControl = nil

            case "q":
                guard let x1 = scanner.number(), let y1 = scanner.number(),
                      let x = scanner.number(), let y = scanner.number() else { return path }
                let c = point(x1, y1)
                current = point(x, y)
                path.addQuadCurve(to: current, control: c)
                lastQuadControl = c
                lastCubicControl = nil

            case "t":
                guard let x = scanner.number(), let y = scanner.number() else { return path }
                let c = mirror(lastQuadControl, around: current)
                current = point(x, y)
                path.addQuadCurve(to: current, control: c)
                lastQuadControl = c
                lastCubicControl = nil

            case "a":
                guard let rx = scanner.number(), let ry = scanner.number(),
                      let rotation = scanner.number(),
                      let largeArc = scanner.flag(), let sweep = scanner.flag(),
                      let x = scanner.number(), let y = scanner.number() else { return path }
                let end = point(x, y)
                addArc(
                    to: &path, from: current, to: end,
                    rx: rx, ry: ry, rotationDegrees: rotation,
                    largeArc: largeArc, sweep: sweep
                )
                current = end
                lastCubicControl = nil
                lastQuadControl = nil

            case "z":
                path.closeSubpath()
                current = subpathStart
                lastCubicControl = nil
                lastQuadControl = nil

            default:
                return path
            }
        }

        return path
    }

    /// Reflects a control point through the current point, which is how the
    /// smooth variants (S, T) find their missing control point.
    private static func mirror(_ control: CGPoint?, around current: CGPoint) -> CGPoint {
        guard let control else { return current }
        return CGPoint(x: 2 * current.x - control.x, y: 2 * current.y - control.y)
    }

    // MARK: Elliptical arcs

    /// SVG describes an arc by where it ends; Core Graphics wants a centre and
    /// two angles. This is the conversion from the SVG specification, followed
    /// by drawing the arc as a few cubic curves (at most 90 degrees each,
    /// where a Bezier approximation of an ellipse stays accurate).
    private static func addArc(
        to path: inout Path,
        from start: CGPoint, to end: CGPoint,
        rx: CGFloat, ry: CGFloat, rotationDegrees: CGFloat,
        largeArc: Bool, sweep: Bool
    ) {
        // Degenerate radii mean a straight line.
        var rx = abs(rx), ry = abs(ry)
        if rx == 0 || ry == 0 || (start.x == end.x && start.y == end.y) {
            path.addLine(to: end)
            return
        }

        let phi = rotationDegrees * .pi / 180
        let cosPhi = cos(phi), sinPhi = sin(phi)

        // Step 1: the midpoint, rotated into the ellipse's own axes.
        let dx = (start.x - end.x) / 2, dy = (start.y - end.y) / 2
        let x1 = cosPhi * dx + sinPhi * dy
        let y1 = -sinPhi * dx + cosPhi * dy

        // Step 2: scale the radii up if they are too small to reach.
        let lambda = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lambda > 1 {
            let scale = sqrt(lambda)
            rx *= scale
            ry *= scale
        }

        // Step 3: the centre, in those same rotated axes, then back out.
        let numerator = max(0, rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1)
        let denominator = rx * rx * y1 * y1 + ry * ry * x1 * x1
        var factor = denominator == 0 ? 0 : sqrt(numerator / denominator)
        if largeArc == sweep { factor = -factor }

        let cx1 = factor * rx * y1 / ry
        let cy1 = -factor * ry * x1 / rx
        let centre = CGPoint(
            x: cosPhi * cx1 - sinPhi * cy1 + (start.x + end.x) / 2,
            y: sinPhi * cx1 + cosPhi * cy1 + (start.y + end.y) / 2
        )

        // Step 4: the start angle and how far the arc sweeps.
        func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            let dot = ux * vx + uy * vy
            let len = sqrt(ux * ux + uy * uy) * sqrt(vx * vx + vy * vy)
            guard len > 0 else { return 0 }
            var a = acos(min(1, max(-1, dot / len)))
            if ux * vy - uy * vx < 0 { a = -a }
            return a
        }

        let startX = (x1 - cx1) / rx, startY = (y1 - cy1) / ry
        let endX = (-x1 - cx1) / rx, endY = (-y1 - cy1) / ry
        let theta1 = angle(1, 0, startX, startY)
        var delta = angle(startX, startY, endX, endY)

        if !sweep && delta > 0 { delta -= 2 * .pi }
        if sweep && delta < 0 { delta += 2 * .pi }

        // Step 5: draw it in segments of 90 degrees or less.
        let segments = max(1, Int(ceil(abs(delta) / (.pi / 2))))
        let step = delta / CGFloat(segments)
        // The magic constant for approximating a circular arc with a cubic.
        let alpha = 4.0 / 3.0 * tan(step / 4)

        var theta = theta1
        for _ in 0..<segments {
            let nextTheta = theta + step

            // A point on the unrotated unit ellipse, and its tangent.
            func onEllipse(_ t: CGFloat) -> CGPoint {
                let ex = rx * cos(t), ey = ry * sin(t)
                return CGPoint(
                    x: cosPhi * ex - sinPhi * ey + centre.x,
                    y: sinPhi * ex + cosPhi * ey + centre.y
                )
            }
            func tangent(_ t: CGFloat) -> CGPoint {
                let ex = -rx * sin(t), ey = ry * cos(t)
                return CGPoint(x: cosPhi * ex - sinPhi * ey, y: sinPhi * ex + cosPhi * ey)
            }

            let p1 = onEllipse(theta), p2 = onEllipse(nextTheta)
            let t1 = tangent(theta), t2 = tangent(nextTheta)

            path.addCurve(
                to: p2,
                control1: CGPoint(x: p1.x + alpha * t1.x, y: p1.y + alpha * t1.y),
                control2: CGPoint(x: p2.x - alpha * t2.x, y: p2.y - alpha * t2.y)
            )
            theta = nextTheta
        }
    }

    // MARK: Tokenizer

    /// Walks the `d` string one token at a time. SVG is loose about
    /// separators: "10-5" is two numbers, ".5.5" is two numbers, and commas
    /// and spaces are interchangeable, so this cannot just split on spaces.
    private struct Tokenizer {
        private let chars: [Character]
        private var index = 0

        init(_ string: String) {
            chars = Array(string)
        }

        private mutating func skipSeparators() {
            while index < chars.count, chars[index] == " " || chars[index] == ","
                || chars[index] == "\n" || chars[index] == "\t" || chars[index] == "\r" {
                index += 1
            }
        }

        mutating func nextCommand() -> Character? {
            skipSeparators()
            guard index < chars.count, chars[index].isLetter else { return nil }
            defer { index += 1 }
            return chars[index]
        }

        var hasNumber: Bool {
            var probe = self
            probe.skipSeparators()
            guard probe.index < probe.chars.count else { return false }
            let c = probe.chars[probe.index]
            return c.isNumber || c == "-" || c == "+" || c == "."
        }

        /// The arc command's two flags are single digits, and may be written
        /// with no separator at all ("0 0 1" or "001"), so they get their own
        /// reader rather than going through `number()`.
        mutating func flag() -> Bool? {
            skipSeparators()
            guard index < chars.count, chars[index] == "0" || chars[index] == "1" else { return nil }
            defer { index += 1 }
            return chars[index] == "1"
        }

        mutating func number() -> CGFloat? {
            skipSeparators()
            let start = index
            var seenDigit = false
            var seenDot = false

            if index < chars.count, chars[index] == "-" || chars[index] == "+" {
                index += 1
            }
            while index < chars.count {
                let c = chars[index]
                if c.isNumber {
                    seenDigit = true
                    index += 1
                } else if c == ".", !seenDot {
                    seenDot = true
                    index += 1
                } else if (c == "e" || c == "E"), seenDigit,
                          index + 1 < chars.count,
                          chars[index + 1].isNumber || chars[index + 1] == "-" || chars[index + 1] == "+" {
                    index += 2
                    while index < chars.count, chars[index].isNumber { index += 1 }
                    break
                } else {
                    break
                }
            }

            guard seenDigit else {
                index = start
                return nil
            }
            return CGFloat(Double(String(chars[start..<index])) ?? 0)
        }
    }
}

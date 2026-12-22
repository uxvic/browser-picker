import SwiftUI

/// Every measurement of the dial, in points, taken from its centre with y pointing down.
/// See design/2026-12-22-dial/BRIEF.md.
enum DialMetrics {
    static let outer: CGFloat = 150
    static let inner: CGFloat = 77
    static let gap: CGFloat = 5
    static let corner: CGFloat = 16
    static let plate = outer + 7
    static let iconDistance = (outer + inner) / 2
    /// The close button: how big it is drawn, and how close the pointer has to be.
    static let orb: CGFloat = 24.75
    static let orbReach: CGFloat = 27.75
    /// A segment answers from here outwards, a little before its own edge.
    static let wedgeReach: CGFloat = 65

    static let pillHeight: CGFloat = 34
    static let fieldWidth: CGFloat = 318
    static let fieldY = outer + 42
    static let habitY = outer + 83
    static let habitMaxWidth: CGFloat = 374

    /// Clear space kept around the drawing so its shadow is never cut by the window edge.
    static let bleed: CGFloat = 48
    static let bottomBleed: CGFloat = 40

    static func contentSize(withHabit: Bool) -> CGSize {
        let bottom = (withHabit ? habitY : fieldY) + pillHeight / 2 + bottomBleed
        return CGSize(width: (plate + bleed) * 2, height: plate + bleed + bottom)
    }

    /// Where the dial's centre sits inside the window's content, y down.
    static let centre = CGPoint(x: plate + bleed, y: plate + bleed)
}

/// The three buttons that live in the field under the dial.
enum DialControl: Int, CaseIterable {
    case remember, privateWindow, copy

    var label: String {
        switch self {
        case .remember: return "Remember this site"
        case .privateWindow: return "Private window"
        case .copy: return "Copy link"
        }
    }

    /// Centre of the button, from the middle of the field.
    var x: CGFloat { DialMetrics.fieldWidth / 2 - 21 - CGFloat(2 - rawValue) * 34 }
}

/// What the pointer is on.
enum DialTarget: Equatable {
    case wedge(Int)
    case orb
    case control(DialControl)
    case always      // "Always" in the habit prompt
    case notNow      // the ✕ in the habit prompt
    case background  // part of the dial, but not a button: dragging it moves the window
    case outside
}

enum DialGeometry {
    static let turn = Double.pi * 2

    /// One segment with rounded corners and an even gap on both sides, whatever the count.
    static func wedge(index: Int, of count: Int) -> Path {
        guard count > 1 else { return donut }
        let span = turn / Double(count)
        let a0 = (Double(index) - 0.5) * span, a1 = a0 + span
        let outer = DialMetrics.outer, inner = DialMetrics.inner
        let g = DialMetrics.gap / 2
        let r = min(DialMetrics.corner, (inner * span - DialMetrics.gap) / 2.4)

        /// A point `along` the segment's first or last side, stepped `aside` into the segment.
        func point(_ along: CGFloat, _ aside: CGFloat, first: Bool) -> CGPoint {
            first
                ? CGPoint(x: sin(a0) * along + cos(a0) * aside, y: -cos(a0) * along + sin(a0) * aside)
                : CGPoint(x: sin(a1) * along - cos(a1) * aside, y: -cos(a1) * along - sin(a1) * aside)
        }
        func angle(from a: CGPoint, to b: CGPoint) -> Double { atan2(b.y - a.y, b.x - a.x) }
        func angle(of p: CGPoint) -> Double { atan2(p.y, p.x) }

        let so = sqrt(pow(outer - r, 2) - pow(g + r, 2))
        let si = sqrt(pow(inner + r, 2) - pow(g + r, 2))
        var path = Path()

        /// Rounds one corner, always the short way round.
        func round(_ centre: CGPoint, _ start: Double, _ end: Double) {
            path.addRelativeArc(center: centre, radius: r,
                                startAngle: .radians(start), delta: .radians(shortest(end - start)))
        }
        let outerFirst = point(so, g + r, first: true), outerLast = point(so, g + r, first: false)
        let innerFirst = point(si, g + r, first: true), innerLast = point(si, g + r, first: false)

        path.move(to: point(si, g, first: true))
        path.addLine(to: point(so, g, first: true))
        round(outerFirst, angle(from: outerFirst, to: point(so, g, first: true)), angle(of: outerFirst))
        path.addRelativeArc(center: .zero, radius: outer, startAngle: .radians(angle(of: outerFirst)),
                            delta: .radians(positive(angle(of: outerLast) - angle(of: outerFirst))))
        round(outerLast, angle(of: outerLast), angle(from: outerLast, to: point(so, g, first: false)))
        path.addLine(to: point(si, g, first: false))
        round(innerLast, angle(from: innerLast, to: point(si, g, first: false)), angle(of: innerLast) + .pi)
        path.addRelativeArc(center: .zero, radius: inner, startAngle: .radians(angle(of: innerLast)),
                            delta: .radians(-positive(angle(of: innerLast) - angle(of: innerFirst))))
        round(innerFirst, angle(of: innerFirst) + .pi, angle(from: innerFirst, to: point(si, g, first: true)))
        path.closeSubpath()
        return path
    }

    /// With a single browser there are no sides, so the segment is the whole ring.
    private static var donut: Path {
        var path = Path()
        path.addRelativeArc(center: .zero, radius: DialMetrics.outer, startAngle: .zero, delta: .radians(turn))
        path.closeSubpath()
        path.move(to: CGPoint(x: DialMetrics.inner, y: 0))
        path.addRelativeArc(center: .zero, radius: DialMetrics.inner, startAngle: .zero, delta: .radians(-turn))
        path.closeSubpath()
        return path
    }

    static func iconCentre(index: Int, of count: Int) -> CGPoint {
        polar(Double(index) * turn / Double(count), DialMetrics.iconDistance)
    }

    /// Angle measured clockwise from the top.
    static func polar(_ angle: Double, _ radius: CGFloat) -> CGPoint {
        CGPoint(x: sin(angle) * radius, y: -cos(angle) * radius)
    }

    static func wedgeIndex(at point: CGPoint, of count: Int) -> Int {
        let angle = positive(atan2(point.x, -point.y))
        return Int((angle / (turn / Double(count))).rounded()) % count
    }

    /// The same angle, expressed as 0 to one full turn.
    static func positive(_ angle: Double) -> Double {
        let rest = angle.truncatingRemainder(dividingBy: turn)
        return rest < 0 ? rest + turn : rest
    }

    /// The same angle, expressed as the shorter way round.
    static func shortest(_ angle: Double) -> Double {
        let p = positive(angle)
        return p > .pi ? p - turn : p
    }
}

/// Text measuring and fitting for the dial. Results are cached because the dial redraws every frame.
enum DialType {
    static func width(_ text: String, _ size: CGFloat, _ weight: NSFont.Weight = .semibold) -> CGFloat {
        let key = "\(size)|\(weight.rawValue)|\(text)"
        if let hit = widths[key] { return hit }
        let w = (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight)]).width
        widths[key] = w
        return w
    }
    private static var widths: [String: CGFloat] = [:]

    /// Shortens from the middle, so both ends of an address stay readable.
    static func middle(_ text: String, to limit: CGFloat, _ size: CGFloat, _ weight: NSFont.Weight = .semibold) -> String {
        guard width(text, size, weight) > limit else { return text }
        let letters = Array(text)
        var head = (letters.count + 1) / 2, tail = letters.count - head
        while head > 1 {
            let candidate = String(letters.prefix(head)) + "…" + String(letters.suffix(tail))
            if width(candidate, size, weight) <= limit { return candidate }
            if tail >= head { tail -= 1 } else { head -= 1 }
        }
        return String(letters.prefix(1)) + "…"
    }

    /// The field's text: full size if it fits, then a little smaller, and only then shortened.
    static func field(_ text: String, slot: CGFloat) -> (text: String, size: CGFloat) {
        var size: CGFloat = 12.5
        while size > 11, width(text, size) > slot { size -= 0.25 }
        return (middle(text, to: slot, size), size)
    }

    /// A browser name set inside its own segment, under the icon.
    struct WedgeLabel {
        var lines: [String]
        var size: CGFloat
        var x: CGFloat
        /// How far the icon and text move up to make room for a second line.
        var lift: CGFloat
        func y(_ line: Int) -> CGFloat { 18.5 + lift + CGFloat(line) * 12.5 }
    }

    static func wedgeLabel(_ name: String, index: Int, of count: Int) -> WedgeLabel {
        let centre = DialGeometry.iconCentre(index: index, of: count)
        let path = DialGeometry.wedge(index: index, of: count)
        let words = name.split(separator: " ").map(String.init)
        var splits = [[name]]
        for cut in words.indices.dropFirst() {
            splits.append([words[..<cut].joined(separator: " "), words[cut...].joined(separator: " ")])
        }
        for size in stride(from: CGFloat(10.5), through: 9, by: -0.5) {
            var best: (label: WedgeLabel, width: CGFloat)?
            for lines in splits {
                var label = WedgeLabel(lines: lines, size: size, x: centre.x, lift: lines.count > 1 ? -6 : 0)
                var low = -CGFloat.infinity, high = CGFloat.infinity
                for (i, line) in lines.enumerated() {
                    let room = freeWidth(in: path, count, centre, label.y(i) - 4, label.y(i) + 4)
                    low = max(low, room.lowerBound + width(line, size) / 2)
                    high = min(high, room.upperBound - width(line, size) / 2)
                }
                guard low <= high else { continue }
                // Even space either side of the text, without pulling the icon far from the segment's middle.
                label.x = min(max((low + high) / 2, centre.x - 4), centre.x + 4)
                label.x = min(max(label.x, low), high)
                if lines.count == 1 { return label }
                let widest = lines.map { width($0, size) }.max() ?? 0
                if best == nil || widest < best!.width { best = (label, widest) }
            }
            if let best { return best.label }
        }
        let room = freeWidth(in: path, count, centre, 14.5, 22.5)
        let text = middle(name, to: room.upperBound - room.lowerBound, 10.5)
        let half = width(text, 10.5) / 2
        let x = min(max(centre.x, room.lowerBound + half), max(room.lowerBound + half, room.upperBound - half))
        return WedgeLabel(lines: [text], size: 10.5, x: x, lift: 0)
    }

    /// The free width of a segment between two heights.
    private static func freeWidth(in path: Path, _ count: Int, _ centre: CGPoint,
                             _ top: CGFloat, _ bottom: CGFloat) -> ClosedRange<CGFloat> {
        var left = -CGFloat.infinity, right = CGFloat.infinity
        for y in [centre.y + top, centre.y + bottom] {
            var l = centre.x, r = centre.x
            while l > -DialMetrics.outer, path.contains(CGPoint(x: l - 1, y: y)) { l -= 1 }
            while r < DialMetrics.outer, path.contains(CGPoint(x: r + 1, y: y)) { r += 1 }
            left = max(left, l)
            right = min(right, r)
        }
        let pad: CGFloat = count > 7 ? 2.5 : 5
        return (left + pad)...max(left + pad, right - pad)
    }
}

/// The "make this a rule?" prompt under the field: its words and where its two buttons are.
struct DialHabit: Equatable {
    let text: String
    let width: CGFloat

    init(browser: String, host: String) {
        let limit = DialMetrics.habitMaxWidth - 108
        func sentence(_ name: String, _ site: String) -> String { "Always use \(name) for \(site)?" }
        let site = DialType.middle(host, to: 128, 11.5, .medium)
        // Too long together: give up some of the browser's name rather than run off the pill.
        var room = DialType.width(browser, 11.5, .medium)
        var line = sentence(browser, site)
        while DialType.width(line, 11.5, .medium) > limit, room > 40 {
            room -= 4
            line = sentence(DialType.middle(browser, to: room, 11.5, .medium), site)
        }
        text = line
        width = DialType.width(line, 11.5, .medium) + 108
    }

    var always: CGRect { CGRect(x: width / 2 - 82, y: -11.5, width: 52, height: 23) }
    var notNow: CGPoint { CGPoint(x: width / 2 - 15, y: 0) }
}

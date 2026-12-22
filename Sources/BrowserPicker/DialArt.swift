import SwiftUI

/// The dial's colours: thin washes over the system's blur, which already lightens or darkens what is
/// behind the window. The plate is set so the two together give the look that was picked.
struct DialPalette {
    let plate, wedge, orb, lit, ink, soft, edge, glow, onInk, done: Color
    let rim: Gradient
    /// Two layers: a wide one for height, a tight one where the edge meets the page.
    let farShadow, nearShadow: Color

    static let light = DialPalette(
        plate: Color(dial: 0xffffff, 0.24), wedge: Color(dial: 0xffffff, 0.55), orb: Color(dial: 0xffffff, 0.9),
        lit: Color(dial: 0x0a7aff), ink: Color(dial: 0x17171a), soft: Color(dial: 0x17171a, 0.62),
        edge: Color(dial: 0x17171a, 0.12), glow: Color(dial: 0x17171a, 0.08), onInk: Color(dial: 0xffffff),
        done: Color(dial: 0x1f7a4d), rim: rim(0.95, 0.35, 0.7),
        farShadow: Color(dial: 0x181820, 0.16), nearShadow: Color(dial: 0x181820, 0.10))

    static let dark = DialPalette(
        plate: Color(dial: 0x0a0a0b, 0.10), wedge: Color(dial: 0xffffff, 0.075), orb: Color(dial: 0xffffff, 0.16),
        lit: Color(dial: 0x0a84ff), ink: Color(dial: 0xf7f7f9), soft: Color(dial: 0xf7f7f9, 0.7),
        edge: Color(dial: 0xffffff, 0.14), glow: Color(dial: 0xffffff, 0.10), onInk: Color(dial: 0x17171a),
        done: Color(dial: 0x7fe0ae), rim: rim(0.34, 0.08, 0.2),
        farShadow: Color(dial: 0x000000, 0.5), nearShadow: Color(dial: 0x000000, 0.4))

    static let onLit = Color.white

    /// Light catching the edge of the glass: strongest at the top, weakest at the sides.
    private static func rim(_ top: Double, _ middle: Double, _ bottom: Double) -> Gradient {
        Gradient(colors: [.white.opacity(top), .white.opacity(middle), .white.opacity(bottom)])
    }
}

private func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
/// Fast start, long settle: things decelerate into place.
private func settle(_ x: Double) -> Double { 1 - pow(1 - clamp(x), 3.4) }
private func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

/// Where each piece of glass is at one moment. The blur behind and the drawing on top both read
/// this, so they always move as one.
struct DialPose {
    let discRadius, fieldY, habitY: CGFloat
    let discOpacity, fieldOpacity, habitOpacity: Double

    init(_ scene: DialScene) {
        let grown = settle(scene.open / 0.2) * (1 - settle(scene.close))
        discRadius = mix(DialMetrics.orbReach + 6, DialMetrics.plate, grown)
        discOpacity = clamp(scene.open / 0.1) * (1 - scene.close * scene.close)
        fieldOpacity = settle((scene.open - 0.16) / 0.26) * (1 - settle(scene.close * 1.3))
        fieldY = mix(DialMetrics.fieldY - 24, DialMetrics.fieldY, fieldOpacity)
        habitOpacity = scene.habit == nil ? 0 : fieldOpacity * settle(scene.habitShown)
        habitY = mix(DialMetrics.habitY - 23, DialMetrics.habitY, fieldOpacity)
    }
}

private extension Color {
    init(dial hex: UInt32, _ opacity: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
                  blue: Double(hex & 255) / 255, opacity: opacity)
    }
}

/// Draws one frame of the dial. Holds no state of its own.
struct DialArt {
    let scene: DialScene
    let palette: DialPalette
    private let pose: DialPose

    init(scene: DialScene, palette: DialPalette) {
        self.scene = scene
        self.palette = palette
        pose = DialPose(scene)
    }

    func draw(in context: GraphicsContext) {
        var c = context
        c.translateBy(x: DialMetrics.centre.x, y: DialMetrics.centre.y)
        glass(c, disc, others: [fieldPill, habitPill])
        for index in scene.browsers.indices { wedge(c, index) }
        orb(c)
        field(c)
        habit(c)
    }

    /// One sheet of glass, in the dial's own coordinates.
    private struct Pane {
        let shape, rim: Path
        let y, shadow: CGFloat
        let opacity: Double
    }

    private var disc: Pane {
        Pane(shape: circle(pose.discRadius), rim: circle(pose.discRadius - 0.5), y: 0, shadow: 0.8, opacity: pose.discOpacity)
    }
    private var fieldPill: Pane { pill(width: DialMetrics.fieldWidth, y: pose.fieldY, opacity: pose.fieldOpacity) }
    private var habitPill: Pane { pill(width: scene.habit?.width ?? 0, y: pose.habitY, opacity: pose.habitOpacity) }

    private func pill(width: CGFloat, y: CGFloat, opacity: Double) -> Pane {
        let h = DialMetrics.pillHeight
        let box = CGRect(x: -width / 2, y: y - h / 2, width: width, height: h)
        return Pane(shape: Path(roundedRect: box, cornerRadius: h / 2),
                    rim: Path(roundedRect: box.insetBy(dx: 0.5, dy: 0.5), cornerRadius: h / 2 - 0.5),
                    y: y, shadow: 0.55, opacity: opacity)
    }

    /// Draws one sheet. Glass is see-through, so a shadow must never fall inside a sheet: it is kept
    /// out of its own outline, and wiped from the `others`.
    private func glass(_ context: GraphicsContext, _ pane: Pane, others: [Pane]) {
        var c = context
        c.opacity = pane.opacity
        c.drawLayer { layer in
            var outside = Path(CGRect(x: -1000, y: -1000, width: 2000, height: 2000))
            outside.addPath(pane.shape)
            layer.clip(to: outside, style: FillStyle(eoFill: true))
            for (color, radius, y) in [(palette.farShadow, 17.0, 14.0), (palette.nearShadow, 2.5, 1.5)] {
                var cast = layer
                cast.addFilter(.shadow(color: color, radius: radius * pane.shadow, x: 0, y: y * pane.shadow, options: .shadowOnly))
                cast.fill(pane.shape, with: .color(.black))
            }
            layer.blendMode = .destinationOut
            for other in others where other.opacity > 0 {
                layer.opacity = other.opacity
                layer.fill(other.shape, with: .color(.black))
            }
        }
        c.fill(pane.shape, with: .color(palette.plate))
        c.stroke(pane.rim, with: .linearGradient(palette.rim, startPoint: CGPoint(x: 0, y: pane.y - DialMetrics.outer),
                                                 endPoint: CGPoint(x: 0, y: pane.y + DialMetrics.outer)), lineWidth: 1)
    }

    private func circle(_ radius: CGFloat, at p: CGPoint = .zero) -> Path {
        Path(ellipseIn: CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2))
    }

    // MARK: Dial

    private func wedge(_ context: GraphicsContext, _ index: Int) {
        let count = scene.browsers.count, browser = scene.browsers[index]
        // Segments open clockwise, one shortly after the other.
        let late = scene.open - Double(index) * 0.21 / Double(count)
        let shown = settle(late / 0.27), alpha = clamp(late / 0.11)
        guard alpha > 0 else { return }

        let lit = scene.lit[index], isPick = scene.picked == index
        let gone = scene.close > 0 ? (isPick ? settle((scene.close - 0.35) / 0.65) : settle(scene.close)) : 0
        var c = context
        c.opacity = alpha * (1 - gone) * (scene.close > 0 && !isPick ? 1 - 0.6 * clamp(scene.close * 3) : 1)
        c.rotate(by: .degrees(-15 * (1 - shown)))
        let scale = mix(0.66, 1, shown) * (1 - 0.2 * gone)
        c.scaleBy(x: scale, y: scale)

        let shape = DialGeometry.wedge(index: index, of: count)
        c.fill(shape, with: .color(palette.wedge))
        if lit > 0.004 {
            var glow = c
            glow.opacity *= lit
            glow.fill(shape, with: .color(palette.lit))
        }

        let centre = DialGeometry.iconCentre(index: index, of: count)
        let label = browser.hasTwin ? DialLabels.label(browser.name, index: index, of: count) : nil
        let x = label?.x ?? centre.x, lift = label?.lift ?? 10
        let size = iconSize(count, lit) * (label == nil ? 1.14 : (label!.lines.count > 1 ? 0.9 : 0.96))
        c.draw(browser.icon, in: CGRect(x: x - size / 2, y: centre.y - 10 + lift - size / 2, width: size, height: size))

        guard let label else { return }
        for (color, amount) in [(palette.ink, 1 - lit), (DialPalette.onLit, lit)] where amount > 0.004 {
            var text = c
            text.opacity *= amount
            for (i, line) in label.lines.enumerated() {
                write(text, line, label.size, .semibold, color, at: CGPoint(x: x, y: centre.y + label.y(i)))
            }
        }
    }

    private func iconSize(_ count: Int, _ lit: Double) -> CGFloat {
        if count <= 7 { return mix(42, 48, lit) }
        return mix(34, 38, lit) * min(1, 9 / CGFloat(count))
    }

    /// The close button. It is the first thing to appear and the last to go.
    private func orb(_ context: GraphicsContext) {
        let grown = settle(scene.open / 0.16), left = 1 - settle((scene.close - 0.45) / 0.55)
        var c = context
        c.opacity = clamp(scene.open / 0.05 + 0.15) * left
        let scale = mix(0.7, 1, grown) * mix(0.6, 1, left)
        c.scaleBy(x: scale, y: scale)
        c.fill(circle(DialMetrics.orb), with: .color(palette.orb))
        c.rotate(by: .degrees(45 * mix(0.35, 1, grown)))
        c.stroke(cross(5.2), with: .color(palette.ink), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
    }

    private func cross(_ arm: CGFloat) -> Path {
        Path {
            $0.move(to: CGPoint(x: -arm, y: 0)); $0.addLine(to: CGPoint(x: arm, y: 0))
            $0.move(to: CGPoint(x: 0, y: -arm)); $0.addLine(to: CGPoint(x: 0, y: arm))
        }
    }

    // MARK: Field

    private func field(_ context: GraphicsContext) {
        guard pose.fieldOpacity > 0 else { return }
        glass(context, fieldPill, others: [disc, habitPill])
        var c = context
        c.opacity = pose.fieldOpacity
        c.translateBy(x: 0, y: pose.fieldY)

        let left = -DialMetrics.fieldWidth / 2
        let divider = DialControl.remember.x - 21
        // One line of text: the old one lifts away while the new one rises into its place.
        var line = c
        line.clip(to: Path(CGRect(x: left, y: -15, width: divider - 4 - left, height: 30)))
        let progress = settle(scene.swap), direction: Double = scene.message == .link ? -1 : 1
        if let leaving = scene.leaving, progress < 1 {
            message(line, leaving, opacity: 1 - clamp(progress * 1.6), rise: -7 * progress * direction, left + 15, divider - 9)
        }
        message(line, scene.message, opacity: scene.leaving == nil ? 1 : progress,
                rise: 7 * (1 - progress) * direction, left + 15, divider - 9)

        c.fill(Path(CGRect(x: divider, y: -8, width: 1, height: 16)), with: .color(palette.edge))
        for control in DialControl.allCases { button(c, control) }
    }

    private func message(_ context: GraphicsContext, _ message: DialMessage, opacity: Double, rise: Double,
                         _ left: CGFloat, _ right: CGFloat) {
        guard opacity > 0.01 else { return }
        var c = context
        c.opacity *= opacity
        c.translateBy(x: 0, y: rise)
        let mark = CGPoint(x: left + 5, y: 0), words: String
        switch message {
        case .link:
            words = scene.host
            if scene.isSecure {
                lock(c, at: CGPoint(x: left + 5.5, y: 0))
            } else {
                c.draw(c.resolve(Text(Image(systemName: "globe")).font(.system(size: 11)).foregroundColor(palette.soft)),
                       at: CGPoint(x: left + 5.5, y: 0))
            }
        case .copied:
            words = "Link copied"
            tick(c, at: CGPoint(x: left + 6, y: 0))
        case .control(let control):
            words = control.label
            icon(c, control, at: mark, palette.soft)
        case .browser(let index):
            words = scene.browsers[index].name
            c.draw(scene.browsers[index].icon, in: CGRect(x: left - 3, y: -9, width: 18, height: 18))
        }
        let fitted = DialType.field(words, slot: right - (left + 18))
        write(c, fitted.text, fitted.size, .semibold, palette.ink, at: CGPoint(x: left + 18, y: 0.5), fromLeft: true)
    }

    private func button(_ c: GraphicsContext, _ control: DialControl) {
        let shape = Path(roundedRect: CGRect(x: control.x - 15, y: -12, width: 30, height: 24), cornerRadius: 12)
        let isOn = (control == .remember && scene.remember) || (control == .privateWindow && scene.isPrivate)
        var glow = c
        glow.opacity *= scene.controlGlow[control.rawValue]
        glow.fill(shape, with: .color(palette.glow))
        if isOn { c.fill(shape, with: .color(palette.ink)) }

        let centre = CGPoint(x: control.x, y: 0)
        guard control == .copy, scene.tick > 0 else {
            icon(c, control, at: centre, isOn ? palette.onInk : palette.soft)
            return
        }
        let done = settle(scene.tick)
        var old = c
        old.opacity *= 1 - done
        icon(old, .copy, at: centre, palette.soft)
        var new = c
        new.opacity *= done
        new.translateBy(x: centre.x, y: 0)
        new.scaleBy(x: mix(0.6, 1, done), y: mix(0.6, 1, done))
        tick(new, at: .zero)
    }

    private func habit(_ context: GraphicsContext) {
        guard let habit = scene.habit, pose.habitOpacity > 0 else { return }
        glass(context, habitPill, others: [disc, fieldPill])
        var c = context
        c.opacity = pose.habitOpacity
        c.translateBy(x: 0, y: pose.habitY)
        write(c, habit.text, 11.5, .medium, palette.ink, at: CGPoint(x: -habit.width / 2 + 14, y: 0.5), fromLeft: true)
        c.fill(Path(roundedRect: habit.always, cornerRadius: habit.always.height / 2), with: .color(palette.ink))
        write(c, "Always", 11, .semibold, palette.onInk, at: CGPoint(x: habit.always.midX, y: 0.5))
        c.translateBy(x: habit.notNow.x, y: 0)
        c.rotate(by: .degrees(45))
        c.stroke(cross(4.2), with: .color(palette.soft), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
    }

    // MARK: Icons and text

    /// Writes one line centred on `p`, or starting at it. Placed by its baseline: a text's own box
    /// is rounded to whole points, which would leave small sizes sitting low.
    private func write(_ c: GraphicsContext, _ string: String, _ size: CGFloat, _ weight: Font.Weight, _ color: Color,
                       at p: CGPoint, fromLeft: Bool = false) {
        let line = c.resolve(Text(verbatim: string).font(.system(size: size, weight: weight)).foregroundColor(color))
        let free = CGSize(width: CGFloat.infinity, height: .infinity)
        let box = line.measure(in: free)
        let top = p.y + size * 0.30 - line.firstBaseline(in: free)
        c.draw(line, at: CGPoint(x: fromLeft ? p.x : p.x - box.width / 2, y: top), anchor: .topLeading)
    }

    private func icon(_ c: GraphicsContext, _ control: DialControl, at p: CGPoint, _ color: Color) {
        switch control {
        case .remember: pin(c, at: p, color)
        case .privateWindow: glasses(c, at: p, color)
        case .copy: sheets(c, at: p, color)
        }
    }

    private func lock(_ c: GraphicsContext, at p: CGPoint) {
        c.fill(Path(roundedRect: CGRect(x: p.x - 3.6, y: p.y - 0.6, width: 7.2, height: 5.6), cornerRadius: 1.3), with: .color(palette.soft))
        let shackle = Path { $0.addRelativeArc(center: CGPoint(x: p.x, y: p.y - 1), radius: 2.3, startAngle: .radians(.pi), delta: .radians(.pi)) }
        c.stroke(shackle, with: .color(palette.soft), lineWidth: 1.3)
    }

    private func glasses(_ c: GraphicsContext, at p: CGPoint, _ color: Color) {
        for side in [-4.6, 4.6] { c.stroke(circle(3.1, at: CGPoint(x: p.x + side, y: p.y)), with: .color(color), lineWidth: 1.4) }
        let bridge = Path { $0.addRelativeArc(center: p, radius: 1.6, startAngle: .radians(.pi * 1.1), delta: .radians(.pi * 0.8)) }
        c.stroke(bridge, with: .color(color), lineWidth: 1.4)
    }

    private func pin(_ context: GraphicsContext, at p: CGPoint, _ color: Color) {
        var c = context
        c.translateBy(x: p.x, y: p.y)
        let lines: [[(CGFloat, CGFloat)]] = [
            [(-3.3, -6), (3.3, -6)],
            [(-2.2, -6), (-2.2, -1.8), (-4.3, 1.2), (4.3, 1.2), (2.2, -1.8), (2.2, -6)],
            [(0, 1.2), (0, 6.2)],
        ]
        let shape = Path { path in for line in lines { path.addLines(line.map { CGPoint(x: $0.0, y: $0.1) }) } }
        c.stroke(shape, with: .color(color), style: StrokeStyle(lineWidth: 1.35, lineCap: .round, lineJoin: .round))
    }

    private func sheets(_ c: GraphicsContext, at p: CGPoint, _ color: Color) {
        let front = Path(roundedRect: CGRect(x: p.x - 2.2, y: p.y - 2.2, width: 7.8, height: 7.8), cornerRadius: 2)
        // The front sheet hides part of the back one. Nothing can be painted over glass, so cut it away.
        var behind = c
        var outside = Path(CGRect(x: p.x - 20, y: p.y - 20, width: 40, height: 40))
        outside.addPath(front)
        behind.clip(to: outside, style: FillStyle(eoFill: true))
        behind.stroke(Path(roundedRect: CGRect(x: p.x - 5.5, y: p.y - 5.5, width: 7.6, height: 7.6), cornerRadius: 2), with: .color(color), lineWidth: 1.3)
        c.stroke(front, with: .color(color), lineWidth: 1.3)
    }

    private func tick(_ c: GraphicsContext, at p: CGPoint) {
        let shape = Path { $0.addLines([CGPoint(x: p.x - 4.4, y: p.y + 0.3), CGPoint(x: p.x - 1.3, y: p.y + 3.4), CGPoint(x: p.x + 4.6, y: p.y - 3.4)]) }
        c.stroke(shape, with: .color(palette.done), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
    }
}

/// Fitting a name into a segment means probing its outline, so each answer is kept.
private enum DialLabels {
    static var known: [String: DialType.WedgeLabel] = [:]
    static func label(_ name: String, index: Int, of count: Int) -> DialType.WedgeLabel {
        let key = "\(index)/\(count)/\(name)"
        if let hit = known[key] { return hit }
        let label = DialType.wedgeLabel(name, index: index, of: count)
        known[key] = label
        return label
    }
}

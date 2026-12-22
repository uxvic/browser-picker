import SwiftUI
import AppKit

/// The dial layout: browsers as segments of a ring around the point you clicked, with one field
/// underneath that shows the address, or the name of whatever the pointer is on.
struct DialView: View {
    @ObservedObject var model: PickerViewModel
    /// Not observed here: it changes every frame, and only `DialFrame` needs to follow it.
    let engine: DialEngine

    private var size: CGSize { DialMetrics.contentSize(withHabit: model.suggestion != nil) }

    var body: some View {
        DialFrame(engine: engine)
            .frame(width: size.width, height: size.height)
            .overlay(DialInput(engine: engine))
            .overlay(spokenLayer)
    }

    /// A drawing says nothing to VoiceOver, so each part gets an invisible, pressable stand-in.
    private var spokenLayer: some View {
        ZStack {
            ForEach(Array(model.browsers.enumerated()), id: \.element.id) { index, browser in
                spoken("Open in \(browser.name)", at: DialGeometry.iconCentre(index: index, of: model.browsers.count),
                       hint: index < 9 ? "Shortcut \(index + 1)" : "") { engine.click(.wedge(index), shift: false) }
            }
            spoken("Close", at: .zero) { engine.click(.orb, shift: false) }
            ForEach(DialControl.allCases, id: \.rawValue) { control in
                spoken(control.label, at: CGPoint(x: control.x, y: DialMetrics.fieldY), isOn: isOn(control)) {
                    engine.click(.control(control), shift: false)
                }
            }
            if model.suggestionVisible, let habit = engine.scene.habit {
                spoken("\(habit.text) Always", at: CGPoint(x: habit.always.midX, y: DialMetrics.habitY)) { engine.click(.always, shift: false) }
                spoken("Not now", at: CGPoint(x: habit.notNow.x, y: DialMetrics.habitY)) { engine.click(.notNow, shift: false) }
            }
        }
        .allowsHitTesting(false)
    }

    private func isOn(_ control: DialControl) -> Bool {
        switch control {
        case .remember: return model.remember
        case .privateWindow: return model.isPrivate
        case .copy: return false
        }
    }

    private func spoken(_ label: String, at point: CGPoint, hint: String = "", isOn: Bool = false,
                        action: @escaping () -> Void) -> some View {
        Color.clear
            .frame(width: 30, height: 30)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityHint(hint)
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { action() }
            .position(x: DialMetrics.centre.x + point.x, y: DialMetrics.centre.y + point.y)
    }
}

private struct DialFrame: View {
    @ObservedObject var engine: DialEngine
    var body: some View { DialPicture(scene: engine.scene) }
}

/// One frame as it appears in the window: frosted glass with the drawing on top.
struct DialPicture: View {
    let scene: DialScene
    var body: some View { DialCanvas(scene: scene).background(DialGlass(scene: scene)) }
}

/// The frosted part: the system's own blur of whatever is behind the window, cut to the shape of
/// the dial and its pills. The system turns it solid when Reduce Transparency is on.
private struct DialGlass: NSViewRepresentable {
    let scene: DialScene
    @Environment(\.colorScheme) private var colorScheme
    func makeNSView(context: Context) -> DialGlassView { DialGlassView() }
    func updateNSView(_ view: DialGlassView, context: Context) { view.show(scene, dark: colorScheme == .dark) }
}

private final class DialGlassView: NSView {
    private let disc = NSVisualEffectView(), field = NSVisualEffectView(), habit = NSVisualEffectView()

    init() {
        super.init(frame: .zero)
        for pane in [disc, field, habit] {
            pane.blendingMode = .behindWindow
            pane.state = .active // stays frosted while another app is in front
            pane.wantsLayer = true
            pane.layer?.masksToBounds = true
            addSubview(pane)
        }
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ scene: DialScene, dark: Bool) {
        // In dark mode a white page shines through most kinds of glass and washes out the white text.
        // The menu kind is the one that keeps names readable there and still lets colour through.
        let material: NSVisualEffectView.Material = dark ? .menu : .hudWindow
        for pane in [disc, field, habit] where pane.material != material { pane.material = material }
        let pose = DialPose(scene)
        let side = pose.discRadius * 2
        place(disc, y: 0, size: CGSize(width: side, height: side), opacity: pose.discOpacity)
        place(field, y: pose.fieldY, size: CGSize(width: DialMetrics.fieldWidth, height: DialMetrics.pillHeight), opacity: pose.fieldOpacity)
        place(habit, y: pose.habitY, size: CGSize(width: scene.habit?.width ?? 0, height: DialMetrics.pillHeight), opacity: pose.habitOpacity)
    }

    private func place(_ pane: NSView, y: CGFloat, size: CGSize, opacity: Double) {
        pane.isHidden = opacity < 0.004
        pane.alphaValue = opacity
        pane.frame = CGRect(x: DialMetrics.centre.x - size.width / 2, y: DialMetrics.centre.y + y - size.height / 2,
                            width: size.width, height: size.height)
        pane.layer?.cornerRadius = size.height / 2
    }
}

/// One drawn frame.
struct DialCanvas: View {
    let scene: DialScene
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Canvas { context, _ in
            DialArt(scene: scene, palette: colorScheme == .dark ? .dark : .light).draw(in: context)
        }
        .accessibilityHidden(true)
    }
}

/// Pointer handling. AppKit rather than SwiftUI gestures, because the picker stays up while other
/// apps are in front: it has to track hover, and take the first click, without being active.
private struct DialInput: NSViewRepresentable {
    let engine: DialEngine
    func makeNSView(context: Context) -> DialInputView { DialInputView(engine: engine) }
    func updateNSView(_ view: DialInputView, context: Context) {}
}

/// Ticks with the screen's own refresh while the dial is moving. SwiftUI's TimelineView would do
/// the same job, but in this kind of window it keeps a processor core busy even when asked to slow down.
private final class DialClock: NSObject {
    private let onTick: () -> Bool
    private var link: AnyObject? // a CADisplayLink, or a Timer before macOS 14

    /// `onTick` returns whether to keep going.
    init(onTick: @escaping () -> Bool) { self.onTick = onTick }

    func start(on view: NSView) {
        guard link == nil, view.window != nil else { return }
        if #available(macOS 14, *) {
            let display = view.displayLink(target: self, selector: #selector(tick))
            display.add(to: .main, forMode: .common)
            link = display
        } else {
            let timer = Timer(timeInterval: 1.0 / 60, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
            RunLoop.main.add(timer, forMode: .common)
            link = timer
        }
    }

    func stop() {
        if #available(macOS 14, *) { (link as? CADisplayLink)?.invalidate() }
        (link as? Timer)?.invalidate()
        link = nil
    }

    @objc private func tick() {
        if !onTick() { stop() }
    }
}

final class DialInputView: NSView {
    private let engine: DialEngine
    private let clock: DialClock
    private var pressed: DialTarget?
    private var pressEvent: NSEvent?

    init(engine: DialEngine) {
        self.engine = engine
        clock = DialClock { [weak engine] in
            guard let engine else { return false }
            engine.advance(to: Date())
            return !engine.isResting
        }
        super.init(frame: .zero)
        engine.onWake = { [weak self] in self.map { $0.clock.start(on: $0) } }
    }
    deinit { clock.stop() }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func isAccessibilityElement() -> Bool { false }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { clock.stop() } else { clock.start(on: self) }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseMoved, .mouseEnteredAndExited],
                                       owner: self, userInfo: nil))
    }

    private func target(_ event: NSEvent) -> DialTarget {
        let p = convert(event.locationInWindow, from: nil)
        return engine.target(at: CGPoint(x: p.x - DialMetrics.centre.x, y: p.y - DialMetrics.centre.y))
    }

    override func mouseMoved(with event: NSEvent) { engine.point(at: target(event)) }
    override func mouseExited(with event: NSEvent) { engine.point(at: .outside) }

    override func mouseDown(with event: NSEvent) {
        guard engine.acceptsClicks else { return }
        pressed = target(event)
        pressEvent = event
    }

    override func mouseDragged(with event: NSEvent) {
        guard let pressed, let start = pressEvent else { return }
        engine.point(at: target(event))
        let moved = hypot(event.locationInWindow.x - start.locationInWindow.x, event.locationInWindow.y - start.locationInWindow.y)
        if pressed == .background, moved > 2 { // empty parts of the dial move the picker, as in the other layouts
            self.pressed = nil
            window?.performDrag(with: start)
        }
    }

    override func mouseUp(with event: NSEvent) {
        defer { pressed = nil; pressEvent = nil }
        guard let pressed, pressed == target(event) else { return }
        engine.click(pressed, shift: event.modifierFlags.contains(.shift))
    }
}

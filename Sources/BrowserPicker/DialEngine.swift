import SwiftUI
import AppKit
import Combine

/// A browser as the dial draws it.
struct DialBrowser {
    let name: String
    let icon: Image
    /// Another browser in the dial has the very same icon, so this one shows its name.
    let hasTwin: Bool
}

/// What the field under the dial is saying.
enum DialMessage: Equatable {
    case link
    case browser(Int)
    case control(DialControl)
    case copied
}

/// Everything needed to draw one frame. Plain values, so a frame can be rendered or tested on its own.
struct DialScene {
    var browsers: [DialBrowser]
    var host: String
    var isSecure: Bool
    var habit: DialHabit?

    /// Seconds since the dial began to open; it is fully open at `DialEngine.openDuration`.
    var open: Double = 0
    /// 0 while in use, travelling to 1 as the dial folds away.
    var close: Double = 0
    var picked: Int?

    /// How lit each segment is, 0 to 1.
    var lit: [Double]

    var message: DialMessage = .link
    var leaving: DialMessage?
    /// Progress from `leaving` to `message`.
    var swap: Double = 1
    var controlGlow = [Double](repeating: 0, count: DialControl.allCases.count)
    /// The copy button turning into a tick, 0 to 1.
    var tick: Double = 0
    var habitShown: Double = 0

    var isPrivate = false
    var remember = false
}

/// Moves the dial from one state to the next, frame by frame. The view asks it for a scene; the
/// window tells it what the pointer is doing; keyboard changes arrive through the view model.
final class DialEngine: ObservableObject {
    static let openDuration = 0.6
    static let closeDuration = 0.26
    /// The click that opened the link may be the first half of a double click. Its second half
    /// would land on the dial, so clicks are ignored for this long.
    static let clickGuard = 0.25

    let model: PickerViewModel
    @Published private(set) var scene: DialScene
    /// True once nothing is moving. The clock stops then, so an open picker costs nothing.
    private(set) var isResting = false
    /// Asks for the clock to run again. Set by whoever owns it.
    var onWake: () -> Void = {}

    /// The segment under the pointer (or chosen with the keys) should be named in the field.
    private var isNaming = false
    private var pointedControl: DialControl?
    private var copiedFor = 0.0
    private var isClosing = false
    private var lastFrame: Date?
    /// Set by the first drawn frame, not at creation: a slow start must not use up the click guard.
    private var shownAt: Date?
    private var watchers: Set<AnyCancellable> = []
    let reduceMotion: Bool
    /// Swapped out in tests, so they never touch the real clipboard.
    var pasteboard = NSPasteboard.general

    init(model: PickerViewModel,
         reduceMotion: Bool = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion) {
        self.model = model
        self.reduceMotion = reduceMotion
        let host = model.host ?? model.url.absoluteString
        scene = DialScene(
            browsers: DialIcons.prepare(model.browsers),
            host: host,
            isSecure: model.url.scheme == "https",
            habit: model.suggestion.map { DialHabit(browser: $0.browser.name, host: host) },
            lit: model.browsers.indices.map { $0 == model.highlighted ? 1 : 0 }
        )
        scene.habitShown = model.suggestionVisible ? 1 : 0

        // Fires for arrow keys, letters and the pointer alike: whoever moved it wants the name.
        model.$highlighted.dropFirst().sink { [weak self] _ in self?.isNaming = true }.store(in: &watchers)
        model.objectWillChange.sink { [weak self] in self?.wake() }.store(in: &watchers)
    }

    // MARK: - Input

    func point(at target: DialTarget) {
        guard !isClosing else { return }
        wake()
        if case .control(let control) = target { pointedControl = control } else { pointedControl = nil }
        if case .wedge(let index) = target {
            if !isNaming || model.highlighted != index {
                Haptics.hover()
                model.highlighted = index
            }
        } else {
            isNaming = false
        }
    }

    var acceptsClicks: Bool {
        guard !isClosing, let shownAt else { return false }
        return Date().timeIntervalSince(shownAt) > Self.clickGuard
    }

    func click(_ target: DialTarget, shift: Bool) {
        guard !isClosing else { return }
        wake()
        switch target {
        case .wedge(let index):
            Haptics.select()
            model.choose(model.browsers[index], forcePrivate: shift)
        case .orb: model.cancel()
        case .control(.remember): model.remember.toggle()
        case .control(.privateWindow): model.togglePrivate()
        case .control(.copy): copyLink()
        case .always: model.acceptSuggestion()
        case .notNow: model.hideSuggestion()
        case .background, .outside: break
        }
    }

    func copyLink() {
        pasteboard.clearContents()
        pasteboard.setString(model.url.absoluteString, forType: .string)
        copiedFor = 1.3
        wake()
    }

    /// Fold the dial back into the point it grew from.
    func beginClosing(picked: Browser?) {
        isClosing = true
        scene.picked = picked.flatMap { choice in model.browsers.firstIndex(of: choice) }
        if let index = scene.picked { scene.lit[index] = 1 }
        wake()
    }

    func target(at point: CGPoint) -> DialTarget {
        let distance = hypot(point.x, point.y)
        if model.suggestionVisible, let habit = scene.habit, abs(point.y - DialMetrics.habitY) <= DialMetrics.pillHeight / 2 {
            let p = CGPoint(x: point.x, y: point.y - DialMetrics.habitY)
            if habit.always.insetBy(dx: 0, dy: -4).contains(p) { return .always }
            if abs(p.x - habit.notNow.x) <= 13 { return .notNow }
            return abs(p.x) <= habit.width / 2 ? .background : .outside
        }
        if abs(point.y - DialMetrics.fieldY) <= DialMetrics.pillHeight / 2, abs(point.x) <= DialMetrics.fieldWidth / 2 {
            return DialControl.allCases.first { abs(point.x - $0.x) <= 17 }.map(DialTarget.control) ?? .background
        }
        if distance < DialMetrics.orbReach { return .orb }
        if distance > DialMetrics.wedgeReach, distance < DialMetrics.plate, !model.browsers.isEmpty {
            return .wedge(DialGeometry.wedgeIndex(at: point, of: model.browsers.count))
        }
        return distance < DialMetrics.plate ? .background : .outside
    }

    // MARK: - Frames

    private func wake() {
        if isResting { lastFrame = nil }
        isResting = false
        onWake()
    }

    func advance(to now: Date) {
        if shownAt == nil { shownAt = now }
        var left = min(1.0 / 30, max(0, now.timeIntervalSince(lastFrame ?? now)))
        lastFrame = now
        var next = scene
        while left > 0 { // small fixed steps, so the motion is the same at any frame rate
            step(&next, min(left, 0.008))
            left -= 0.008
        }
        scene = next
        isResting = isSettled
    }

    private func step(_ scene: inout DialScene, _ dt: Double) {
        func ease(_ value: inout Double, to goal: Double, _ time: Double) {
            value += (goal - value) * (1 - exp(-dt / time))
        }
        scene.open = reduceMotion ? Self.openDuration : min(Self.openDuration, scene.open + dt)
        if isClosing { scene.close = min(1, scene.close + dt / Self.closeDuration) }
        scene.isPrivate = model.isPrivate
        scene.remember = model.remember

        for i in scene.lit.indices {
            let on = i == model.highlighted
            ease(&scene.lit[i], to: on ? 1 : 0, on ? 0.045 : 0.09)
        }

        copiedFor = max(0, copiedFor - dt)
        if wantedMessage != scene.message, !isClosing {
            scene.leaving = scene.message
            scene.message = wantedMessage
            scene.swap = 0
        }
        scene.swap = min(1, scene.swap + dt / 0.2)
        scene.tick = min(1, max(0, scene.tick + (copiedFor > 0 ? dt : -dt) / 0.16))
        for control in DialControl.allCases {
            ease(&scene.controlGlow[control.rawValue], to: control == pointedControl ? 1 : 0, 0.05)
        }
        scene.habitShown = min(1, max(0, scene.habitShown + (model.suggestionVisible ? dt : -dt) / 0.16))
    }

    private var wantedMessage: DialMessage {
        if copiedFor > 0 { return .copied }
        if isNaming, model.browsers.indices.contains(model.highlighted) { return .browser(model.highlighted) }
        if let pointedControl { return .control(pointedControl) }
        return .link
    }

    private var isSettled: Bool {
        guard scene.open >= Self.openDuration, !isClosing || scene.close >= 1, copiedFor == 0, wantedMessage == scene.message || isClosing, scene.swap >= 1,
              scene.tick == 0 else { return false }
        let litDone = scene.lit.enumerated().allSatisfy { abs($1 - ($0 == model.highlighted ? 1 : 0)) < 0.004 }
        let glowDone = DialControl.allCases.allSatisfy { abs(scene.controlGlow[$0.rawValue] - ($0 == pointedControl ? 1 : 0)) < 0.004 }
        return litDone && glowDone && scene.habitShown == (model.suggestionVisible ? 1 : 0)
    }
}

/// Prepares browser icons once per picker: sized for the dial, and checked for look-alikes.
enum DialIcons {
    static func prepare(_ browsers: [Browser]) -> [DialBrowser] {
        let prints = browsers.map { pixels($0.icon, side: 24) }
        return browsers.enumerated().map { index, browser in
            let twin = prints.indices.contains { $0 != index && isSame(prints[$0], prints[index]) }
            return DialBrowser(name: browser.name, icon: drawable(browser.icon), hasTwin: twin)
        }
    }

    /// 1 on a 0 to 255 scale: a cloned app measures 0, Chrome against Chrome for Testing 3.
    private static func isSame(_ a: [UInt8], _ b: [UInt8]) -> Bool {
        guard !a.isEmpty, a.count == b.count else { return false }
        let total = zip(a, b).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        return Double(total) / Double(a.count) < 1
    }

    private static func bitmap(_ icon: NSImage, side: Int) -> NSBitmapImageRep? {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: side * 4, bitsPerPixel: 32) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        icon.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        return rep
    }

    private static func pixels(_ icon: NSImage, side: Int) -> [UInt8] {
        guard let rep = bitmap(icon, side: side), let data = rep.bitmapData else { return [] }
        return Array(UnsafeBufferPointer(start: data, count: rep.bytesPerRow * side))
    }

    /// Drawn at up to 52 points, so 128 pixels stays sharp on a Retina screen.
    private static func drawable(_ icon: NSImage) -> Image {
        guard let image = bitmap(icon, side: 128)?.cgImage else { return Image(nsImage: icon) }
        return Image(decorative: image, scale: 1).interpolation(.high)
    }
}

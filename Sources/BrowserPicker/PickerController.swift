import AppKit
import SwiftUI

/// Shows the picker panel for an incoming URL and routes the user's choice.
final class PickerController {
    static let shared = PickerController()

    private var panel: PickerPanel?
    private var model: PickerViewModel?
    private var keyMonitor: Any?

    /// Present the picker for `url`. If there are no other browsers, nothing useful can
    /// be done, so we bail quietly.
    func show(url: URL, browsers: [Browser]) {
        guard !browsers.isEmpty else { return }
        close()

        let host = Self.normalizedHost(url)

        // Smart default: pre-highlight the browser you use most for this site (else last-used).
        var initialHighlight = 0
        if let topID = UsageStats.shared.topBrowser(forHost: host)?.id,
           let index = browsers.firstIndex(where: { $0.id == topID }) {
            initialHighlight = index
        } else if let lastID = UsageStats.shared.lastBrowser,
                  let index = browsers.firstIndex(where: { $0.id == lastID }) {
            initialHighlight = index
        }

        // Rule suggestion: if a clear habit exists for this host, offer to make it a rule.
        var suggestion: PickerViewModel.Suggestion?
        if let hint = UsageStats.shared.ruleSuggestion(forHost: host),
           let browser = browsers.first(where: { $0.id == hint.browserID }) {
            suggestion = PickerViewModel.Suggestion(browser: browser, count: hint.count)
        }

        let model = PickerViewModel(
            url: url,
            browsers: browsers,
            initialHighlight: initialHighlight,
            suggestion: suggestion,
            showKeyboardHint: UsageStats.shared.showKeyboardHint,
            layout: Preferences.shared.pickerLayout,
            onChoose: { [weak self] browser, isPrivate, remember in
                self?.choose(url: url, browser: browser, isPrivate: isPrivate, remember: remember)
            },
            onCancel: { [weak self] in self?.close() },
            onDismissSuggestion: {
                if let host { UsageStats.shared.dismissSuggestion(forHost: host) }
            }
        )
        self.model = model

        // Size the SwiftUI content.
        let hosting = NSHostingView(rootView: PickerView(model: model))
        hosting.layoutSubtreeIfNeeded()
        var size = hosting.fittingSize
        if size.width < 1 || size.height < 1 { size = NSSize(width: 360, height: 150) }

        // Rounded, vibrant container.
        let container = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        container.material = .popover
        container.blendingMode = .behindWindow
        container.state = .active
        container.wantsLayer = true
        container.layer?.cornerRadius = 16
        container.layer?.cornerCurve = .continuous
        container.layer?.masksToBounds = true
        container.layer?.borderWidth = 0.5
        container.layer?.borderColor = NSColor.separatorColor.cgColor
        hosting.frame = container.bounds
        hosting.autoresizingMask = [.width, .height]
        container.addSubview(hosting)

        let panel = PickerPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.contentView = container
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        // The picker is persistent and follows the user: .canJoinAllSpaces pins it to every
        // Space (so a three-finger swipe doesn't leave it behind), .stationary keeps it put
        // during Exposé, .fullScreenAuxiliary lets it show over full-screen apps.
        // (Do NOT add .moveToActiveSpace — it's mutually exclusive with .canJoinAllSpaces and
        // throws NSInternalInconsistencyException.)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        position(panel, size: size)
        self.panel = panel

        installKeyMonitor()
        // Deliberately NO didResignKey observer: the picker must persist when focus leaves
        // it (Space switch, app switch). It dismisses only via ✕, Esc, or choosing a browser.

        animateIn(panel)
    }

    /// Springy entrance: a subtle scale-pop + rise + fade.
    private func animateIn(_ panel: NSPanel) {
        let finalFrame = panel.frame
        // Start a touch smaller and lower, centered on the final frame, then overshoot to size.
        let scale: CGFloat = 0.92
        let startWidth = finalFrame.width * scale
        let startHeight = finalFrame.height * scale
        let startFrame = NSRect(
            x: finalFrame.midX - startWidth / 2,
            y: finalFrame.midY - startHeight / 2 - 6,
            width: startWidth,
            height: startHeight
        )
        panel.setFrame(startFrame, display: false)
        panel.alphaValue = 0

        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.26
            // Back-ease-out: a gentle overshoot for a spring-like pop.
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.34, 1.45, 0.5, 1)
            panel.animator().setFrame(finalFrame, display: true)
            panel.animator().alphaValue = 1
        }
    }

    // MARK: - Actions

    private func choose(url: URL, browser: Browser, isPrivate: Bool, remember: Bool) {
        let host = Self.normalizedHost(url)
        UsageStats.shared.record(host: host, browserID: browser.id)
        if remember, let host {
            RulesStore.shared.addRule(pattern: host, browserID: browser.id)
        }
        LauncherService.open(url, in: browser, private: isPrivate)
        close()
    }

    private static func normalizedHost(_ url: URL) -> String? {
        url.host.map { $0.hasPrefix("www.") ? String($0.dropFirst(4)) : $0 }
    }

    func close() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor); self.keyMonitor = nil }
        panel?.orderOut(nil)
        panel = nil
        model = nil
    }

    // MARK: - Positioning

    private func position(_ panel: NSPanel, size: NSSize) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        var origin = NSPoint(x: mouse.x - size.width / 2, y: mouse.y - size.height / 2)
        if let visible = screen?.visibleFrame {
            origin.x = min(max(origin.x, visible.minX + 8), visible.maxX - size.width - 8)
            origin.y = min(max(origin.y, visible.minY + 8), visible.maxY - size.height - 8)
        }
        panel.setFrameOrigin(origin)
    }

    // MARK: - Keyboard

    private func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let model = self?.model else { return event }
            let shift = event.modifierFlags.contains(.shift)
            switch event.keyCode {
            case 53:                       // Esc
                model.cancel(); return nil
            case 123, 126:                 // Left / Up
                Haptics.hover(); model.movePrevious(); return nil
            case 124, 125:                 // Right / Down
                Haptics.hover(); model.moveNext(); return nil
            case 36, 76:                   // Return / keypad Enter
                Haptics.select(); model.confirmHighlighted(forcePrivate: shift); return nil
            default:
                if let character = event.charactersIgnoringModifiers?.first {
                    if let digit = character.wholeNumberValue, (1...9).contains(digit) {
                        Haptics.select(); model.chooseNumber(digit, forcePrivate: shift); return nil
                    }
                    if character.isLetter {
                        Haptics.hover(); model.highlightByLetter(character); return nil
                    }
                }
                return event
            }
        }
    }
}

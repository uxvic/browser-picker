import AppKit

/// A borderless floating panel that can still become key (so it can receive keystrokes)
/// without forcing a full app activation.
final class PickerPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

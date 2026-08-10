import AppKit

/// Subtle trackpad haptics for the picker. No-ops on hardware without a Force Touch
/// trackpad, so it's always safe to call.
enum Haptics {
    static func hover() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    static func select() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }
}

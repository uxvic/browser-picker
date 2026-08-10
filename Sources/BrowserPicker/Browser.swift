import AppKit

/// A browser installed on this Mac that can open http/https links.
struct Browser: Identifiable, Equatable {
    let id: String      // bundle identifier, e.g. com.apple.Safari
    let name: String    // display name, e.g. "Safari"
    let url: URL         // location of the .app bundle
    let icon: NSImage

    static func == (lhs: Browser, rhs: Browser) -> Bool { lhs.id == rhs.id }
}

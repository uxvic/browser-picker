import AppKit

/// Reads and sets whether this app is the system default web browser.
enum DefaultBrowserService {
    private static let probe = URL(string: "https://example.com")!

    /// True if this app is currently the default handler for https.
    static var isDefault: Bool {
        guard let handler = NSWorkspace.shared.urlForApplication(toOpen: probe) else { return false }
        return Bundle(url: handler)?.bundleIdentifier == Bundle.main.bundleIdentifier
    }

    /// Ask macOS to make this app the default for http + https. macOS shows its own
    /// one-time confirmation dialog; we cannot (and should not) bypass it.
    static func setAsDefault(completion: @escaping (Bool) -> Void) {
        let me = Bundle.main.bundleURL
        let group = DispatchGroup()
        for scheme in ["http", "https"] {
            group.enter()
            NSWorkspace.shared.setDefaultApplication(at: me, toOpenURLsWithScheme: scheme) { _ in
                group.leave()
            }
        }
        group.notify(queue: .main) { completion(isDefault) }
    }
}

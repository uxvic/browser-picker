import AppKit

/// Discovers the browsers installed on this Mac.
enum BrowserRegistry {
    /// A throwaway https URL used purely to ask Launch Services "who can open this?".
    private static let probe = URL(string: "https://example.com")!

    /// All installed browsers, deduplicated by bundle id and excluding this app itself.
    static func detect() -> [Browser] {
        let selfID = Bundle.main.bundleIdentifier
        let handlers = NSWorkspace.shared.urlsForApplications(toOpen: probe)

        var seen = Set<String>()
        var browsers: [Browser] = []
        for appURL in handlers {
            guard let bundle = Bundle(url: appURL),
                  let bundleID = bundle.bundleIdentifier,
                  bundleID != selfID,
                  !seen.contains(bundleID) else { continue }
            seen.insert(bundleID)

            let icon = NSWorkspace.shared.icon(forFile: appURL.path)
            icon.size = NSSize(width: 64, height: 64)
            browsers.append(Browser(id: bundleID, name: displayName(bundle, appURL), url: appURL, icon: icon))
        }
        // Stable, predictable order until the user can customise it (Settings, later).
        return browsers.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func displayName(_ bundle: Bundle, _ appURL: URL) -> String {
        let info = bundle.infoDictionary
        let raw = (info?["CFBundleDisplayName"] as? String)
            ?? (info?["CFBundleName"] as? String)
            ?? appURL.deletingPathExtension().lastPathComponent
        return friendly(raw)
    }

    /// Tidy up vendor-y names so they fit and read cleanly in the picker:
    /// "Brave Browser" → "Brave", "Tor Browser" → "Tor", "Google Chrome" → "Chrome".
    private static func friendly(_ raw: String) -> String {
        var name = raw
        for prefix in ["Google ", "Microsoft "] where name.hasPrefix(prefix) {
            name = String(name.dropFirst(prefix.count))
        }
        if name.hasSuffix(" Browser") {
            name = String(name.dropLast(" Browser".count))
        }
        return name
    }
}

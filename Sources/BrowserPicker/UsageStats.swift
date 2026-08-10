import Foundation

/// Learns which browser you tend to pick for each site, to power the smart default and
/// the "want a rule for this?" suggestion. Everything stays local in UserDefaults.
final class UsageStats {
    static let shared = UsageStats()

    /// host → (browserID → number of times chosen)
    private var counts: [String: [String: Int]]
    private var lastBrowserID: String?
    private var totalPicks: Int
    /// hosts where the user declined a rule suggestion — don't nag again.
    private var dismissedHosts: Set<String>

    /// How many times you pick the same browser for a host before we suggest a rule.
    static let suggestionThreshold = 3

    private let defaults = UserDefaults.standard

    private init() {
        counts = (defaults.dictionary(forKey: "usageCounts") as? [String: [String: Int]]) ?? [:]
        lastBrowserID = defaults.string(forKey: "usageLastBrowser")
        totalPicks = defaults.integer(forKey: "usageTotalPicks")
        dismissedHosts = Set(defaults.stringArray(forKey: "usageDismissedHosts") ?? [])
    }

    // MARK: - Recording

    func record(host: String?, browserID: String) {
        lastBrowserID = browserID
        totalPicks += 1
        if let host, !host.isEmpty {
            counts[host, default: [:]][browserID, default: 0] += 1
        }
        save()
    }

    func dismissSuggestion(forHost host: String) {
        dismissedHosts.insert(host)
        save()
    }

    // MARK: - Reads

    var lastBrowser: String? { lastBrowserID }
    var showKeyboardHint: Bool { totalPicks < 15 }

    /// The browser most often chosen for this host, if any.
    func topBrowser(forHost host: String?) -> (id: String, count: Int)? {
        guard let host, let map = counts[host],
              let best = map.max(by: { $0.value < $1.value }) else { return nil }
        return (best.key, best.value)
    }

    /// Suggest a rule when a clear habit exists for this host and we haven't been told to stop.
    func ruleSuggestion(forHost host: String?) -> (browserID: String, count: Int)? {
        guard let host, !dismissedHosts.contains(host),
              let top = topBrowser(forHost: host),
              top.count >= Self.suggestionThreshold else { return nil }
        return (top.id, top.count)
    }

    // MARK: - Persistence

    private func save() {
        defaults.set(counts, forKey: "usageCounts")
        defaults.set(lastBrowserID, forKey: "usageLastBrowser")
        defaults.set(totalPicks, forKey: "usageTotalPicks")
        defaults.set(Array(dismissedHosts), forKey: "usageDismissedHosts")
    }
}

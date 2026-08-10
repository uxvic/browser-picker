import Foundation

/// A routing rule: links whose URL matches `pattern` open directly in `browserID`,
/// skipping the picker.
///
/// Pattern forms:
///   - Bare domain ("github.com")      → matches that host and its subdomains.
///   - Glob with * or ? ("*.figma.com") → wildcard match on the host.
///   - Contains "/" ("github.com/work/*") → wildcard match on host + path.
struct Rule: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var pattern: String
    var browserID: String
    var enabled: Bool = true

    func matches(_ url: URL) -> Bool {
        guard enabled, let host = url.host?.lowercased() else { return false }
        let p = pattern.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !p.isEmpty else { return false }

        if p.contains("/") {
            let hostPath = host + url.path(percentEncoded: false)
            return Rule.glob(p, hostPath) || Rule.glob(p, hostPath + "/")
        }
        if p.contains("*") || p.contains("?") {
            return Rule.glob(p, host)
        }
        // Bare domain: exact host or any subdomain of it.
        return host == p || host.hasSuffix("." + p)
    }

    /// Shell-style glob match using NSPredicate's LIKE (`*` = any run, `?` = one char).
    private static func glob(_ pattern: String, _ string: String) -> Bool {
        NSPredicate(format: "SELF LIKE[c] %@", pattern).evaluate(with: string)
    }
}

import Foundation

/// Lightweight assertions for the rule matcher, run via `BrowserPicker --test-rules`.
enum RuleTests {
    static func run() {
        var pass = 0, fail = 0

        func check(_ pattern: String, _ urlString: String, _ expected: Bool, enabled: Bool = true) {
            let rule = Rule(pattern: pattern, browserID: "x", enabled: enabled)
            let got = URL(string: urlString).map(rule.matches) ?? false
            let ok = (got == expected)
            ok ? (pass += 1) : (fail += 1)
            print("\(ok ? "PASS" : "FAIL")  [\(pattern)]\(enabled ? "" : " (off)")  vs  \(urlString)  → \(got) (want \(expected))")
        }

        // Bare domain matches host + subdomains, not lookalikes.
        check("github.com", "https://github.com/a/b", true)
        check("github.com", "https://www.github.com/x", true)
        check("github.com", "https://gist.github.com/x", true)
        check("github.com", "https://notgithub.com/x", false)
        check("github.com", "https://github.com.evil.com/x", false)

        // Host globs.
        check("*.figma.com", "https://team.figma.com/file", true)
        check("*.figma.com", "https://figma.com/file", false)
        check("*.slack.com", "https://app.slack.com/client", true)

        // Host + path globs.
        check("github.com/work/*", "https://github.com/work/repo", true)
        check("github.com/work/*", "https://github.com/personal/repo", false)

        // Disabled rules never match.
        check("github.com", "https://github.com/", false, enabled: false)

        print("\nRULES TESTS: \(pass) passed, \(fail) failed")
    }
}

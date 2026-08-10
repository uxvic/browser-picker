import AppKit

/// Opens a URL in a specific browser, optionally in a private/incognito window.
enum LauncherService {
    static func open(_ url: URL,
                     in browser: Browser,
                     private isPrivate: Bool = false,
                     completion: ((Error?) -> Void)? = nil) {
        // Private mode: launch the browser's binary directly with its private flag, which
        // reliably opens a private window even when the browser is already running.
        if isPrivate, let flag = privateFlag(for: browser.id),
           let executable = Bundle(url: browser.url)?.executableURL {
            let process = Process()
            process.executableURL = executable
            process.arguments = [flag, url.absoluteString]
            do {
                try process.run()
                DispatchQueue.main.async { completion?(nil) }
                return
            } catch {
                // Fall through to a normal open if the direct launch fails.
            }
        }

        // Normal mode: if the link is already open in a tab there, jump to it (and bring the
        // browser to the front) instead of opening a duplicate. AppleScript can block (and may
        // show the Automation prompt), so do it off the main thread; the picker closes meanwhile.
        if !isPrivate, TabFocusService.canFocus(browser.id) {
            DispatchQueue.global(qos: .userInitiated).async {
                if TabFocusService.focusExistingTab(url, in: browser) {
                    DispatchQueue.main.async { completion?(nil) }
                } else {
                    DispatchQueue.main.async { normalOpen(url, browser, completion) }
                }
            }
            return
        }

        normalOpen(url, browser, completion)
    }

    private static func normalOpen(_ url: URL, _ browser: Browser, _ completion: ((Error?) -> Void)?) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.open([url], withApplicationAt: browser.url, configuration: configuration) { _, error in
            DispatchQueue.main.async { completion?(error) }
        }
    }

    /// The command-line flag that opens a private/incognito window, by browser bundle id.
    /// Returns nil for browsers with no CLI private flag (e.g. Safari) → caller opens normally.
    private static func privateFlag(for bundleID: String) -> String? {
        switch bundleID {
        case "com.microsoft.edgemac":
            return "--inprivate"
        case "org.mozilla.firefox":
            return "-private-window"
        case "com.google.Chrome", "com.brave.Browser", "com.vivaldi.Vivaldi",
             "com.operasoftware.Opera", "org.chromium.Chromium",
             "company.thebrowser.Browser", "company.thebrowser.dia":
            return "--incognito"
        default:
            return nil
        }
    }
}

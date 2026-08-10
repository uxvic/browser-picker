import AppKit

/// Tries to focus an already-open tab for a URL in a given browser (via AppleScript),
/// so picking a browser jumps to the existing tab instead of opening a duplicate.
///
/// Works for Safari and Chromium-family browsers (Chrome, Brave, Edge, …). Firefox, Arc,
/// Dia and others aren't reliably scriptable for this, so they return false and the caller
/// falls back to a normal open. Requires the one-time macOS Automation permission per
/// browser (prompted on first use; see NSAppleEventsUsageDescription in Info.plist).
enum TabFocusService {
    private enum Family { case safari, chromium }

    /// True if we can attempt tab-focusing for this browser (right family + currently running).
    static func canFocus(_ bundleID: String) -> Bool {
        family(for: bundleID) != nil && isRunning(bundleID)
    }

    /// Returns true if an existing tab was found and brought to the front.
    static func focusExistingTab(_ url: URL, in browser: Browser) -> Bool {
        guard let family = family(for: browser.id), isRunning(browser.id) else { return false }

        let target = escape(url.absoluteString)
        let source = (family == .safari) ? safariScript(browser.id, target)
                                         : chromiumScript(browser.id, target)

        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return false }
        let output = script.executeAndReturnError(&error)
        if error != nil { return false }
        return output.stringValue == "found"
    }

    // MARK: - Helpers

    private static func isRunning(_ bundleID: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }

    private static func family(for bundleID: String) -> Family? {
        switch bundleID {
        case "com.apple.Safari", "com.apple.SafariTechnologyPreview":
            return .safari
        case "com.google.Chrome", "com.google.Chrome.canary", "com.google.chrome.for.testing",
             "com.brave.Browser", "com.microsoft.edgemac", "com.vivaldi.Vivaldi",
             "com.operasoftware.Opera", "org.chromium.Chromium":
            return .chromium
        default:
            return nil // Firefox, Arc, Dia, Tor, … → caller opens normally
        }
    }

    private static func escape(_ string: String) -> String {
        string.replacingOccurrences(of: "\\", with: "\\\\")
              .replacingOccurrences(of: "\"", with: "\\\"")
    }

    /// Match is exact, tolerant of a trailing-slash difference either way.
    private static func chromiumScript(_ bundleID: String, _ target: String) -> String {
        """
        tell application id "\(bundleID)"
            set theURL to "\(target)"
            repeat with w in windows
                set i to 0
                repeat with t in tabs of w
                    set i to i + 1
                    set u to (URL of t)
                    if u is theURL or u is (theURL & "/") or (u & "/") is theURL then
                        set active tab index of w to i
                        set index of w to 1
                        activate
                        return "found"
                    end if
                end repeat
            end repeat
            return "notfound"
        end tell
        """
    }

    private static func safariScript(_ bundleID: String, _ target: String) -> String {
        """
        tell application id "\(bundleID)"
            set theURL to "\(target)"
            repeat with w in windows
                repeat with t in tabs of w
                    set u to (URL of t)
                    if u is theURL or u is (theURL & "/") or (u & "/") is theURL then
                        set current tab of w to t
                        set index of w to 1
                        activate
                        return "found"
                    end if
                end repeat
            end repeat
            return "notfound"
        end tell
        """
    }
}

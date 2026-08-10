// Browser Picker — a macOS menu-bar app that lets you choose which browser opens a link.
//
// Runs as a background agent (no Dock icon). Once set as the system default browser,
// macOS routes every http/https link to us; we show a picker and open the link in the
// browser you choose.

import AppKit

// Development-only: run rule-matching assertions and exit.
if CommandLine.arguments.contains("--test-rules") {
    RuleTests.run()
    exit(0)
}

// Development-only: render a named surface to a PNG and exit. (See Snapshot.swift.)
if let index = CommandLine.arguments.firstIndex(of: "--render"),
   index + 2 < CommandLine.arguments.count {
    _ = NSApplication.shared // initialize AppKit / window-server connection
    MainActor.assumeIsolated {
        Snapshot.render(CommandLine.arguments[index + 1], to: CommandLine.arguments[index + 2])
    }
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // menu-bar agent; mirrors LSUIElement in Info.plist
app.run()

import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var onboardingWindow: NSWindow?
    private let store = BrowserStore.shared

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        if !UserDefaults.standard.bool(forKey: "hasOnboarded") {
            showOnboarding()
        }
    }

    // MARK: - Link interception

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        store.reload()

        // A matching rule opens the link directly, skipping the picker.
        if let rule = RulesStore.shared.firstMatch(for: url),
           let browser = store.items.first(where: { $0.id == rule.browserID })?.browser {
            LauncherService.open(url, in: browser)
            return
        }
        PickerController.shared.show(url: url, browsers: store.enabled)
    }

    // MARK: - Menu bar

    private func setupMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "arrow.triangle.branch",
                                     accessibilityDescription: "Browser Picker")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        if DefaultBrowserService.isDefault {
            let ok = NSMenuItem(title: "Browser Picker is your default", action: nil, keyEquivalent: "")
            ok.state = .on
            menu.addItem(ok)
        } else {
            add(menu, "Set as default browser…", #selector(setAsDefault))
        }

        menu.addItem(.separator())
        add(menu, "Settings…", #selector(showSettings), key: ",")
        add(menu, "Show test picker", #selector(showTestPicker))
        menu.addItem(.separator())
        add(menu, "Quit Browser Picker", #selector(quit), key: "q")
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: action, keyEquivalent: key)
        menuItem.target = self
        menu.addItem(menuItem)
        return menuItem
    }

    // MARK: - Actions

    @objc private func setAsDefault() {
        DefaultBrowserService.setAsDefault { _ in }
    }

    @objc private func showTestPicker() {
        store.reload()
        let url = URL(string: "https://github.com/anthropics/anthropic-sdk-python/pull/1234")!
        PickerController.shared.show(url: url, browsers: store.enabled)
    }

    @objc private func showSettings() {
        if settingsWindow == nil {
            settingsWindow = makeWindow(title: "Browser Picker Settings",
                                        view: SettingsView(store: store, rules: RulesStore.shared))
        }
        present(settingsWindow)
    }

    private func showOnboarding() {
        if onboardingWindow == nil {
            onboardingWindow = makeWindow(title: "Welcome to Browser Picker",
                                          view: OnboardingView(store: store, onDone: { [weak self] in
                                              UserDefaults.standard.set(true, forKey: "hasOnboarded")
                                              self?.onboardingWindow?.close()
                                          }))
        }
        present(onboardingWindow)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    // MARK: - Window helpers

    private func makeWindow(title: String, view: some View) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = title
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    private func present(_ window: NSWindow?) {
        guard let window else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}

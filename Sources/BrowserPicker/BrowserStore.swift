import AppKit
import Combine

/// A detected browser plus the user's enable/disable choice.
struct BrowserItem: Identifiable, Equatable {
    let browser: Browser
    var isEnabled: Bool
    var id: String { browser.id }
}

/// Single source of truth for the browser list: merges what's installed (BrowserRegistry)
/// with the user's saved order + hidden set, and persists changes to UserDefaults.
final class BrowserStore: ObservableObject {
    static let shared = BrowserStore()

    @Published private(set) var items: [BrowserItem] = []

    private let defaults = UserDefaults.standard
    private let orderKey = "browserOrder"
    private let disabledKey = "disabledBrowsers"

    init() { reload() }

    /// Re-scan installed browsers and re-apply saved order + hidden set.
    func reload() {
        let detected = BrowserRegistry.detect()
        let savedOrder = defaults.stringArray(forKey: orderKey) ?? []
        let disabled = Set(defaults.stringArray(forKey: disabledKey) ?? [])

        let rank: (String) -> Int = { savedOrder.firstIndex(of: $0) ?? Int.max }
        let ordered = detected.sorted { a, b in
            let ra = rank(a.id), rb = rank(b.id)
            return ra != rb ? ra < rb
                : a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
        items = ordered.map { BrowserItem(browser: $0, isEnabled: !disabled.contains($0.id)) }
    }

    /// The browsers the picker should show, in order.
    var enabled: [Browser] { items.filter(\.isEnabled).map(\.browser) }

    // MARK: - Edits (from Settings)

    func setEnabled(_ id: String, _ on: Bool) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isEnabled = on
        persist()
    }

    func move(_ id: String, by delta: Int) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let target = index + delta
        guard items.indices.contains(target) else { return }
        items.swapAt(index, target)
        persist()
    }

    /// Drag-to-reorder: move `id` to sit at the position currently held by `targetID`.
    func reorder(_ id: String, toIndexOf targetID: String) {
        guard id != targetID, let from = items.firstIndex(where: { $0.id == id }) else { return }
        let moved = items.remove(at: from)
        if let to = items.firstIndex(where: { $0.id == targetID }) {
            items.insert(moved, at: to)
        } else {
            items.append(moved)
        }
        persist()
    }

    private func persist() {
        defaults.set(items.map(\.id), forKey: orderKey)
        defaults.set(items.filter { !$0.isEnabled }.map(\.id), forKey: disabledKey)
    }
}

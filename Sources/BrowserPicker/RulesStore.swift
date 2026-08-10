import Foundation
import Combine

/// Stores routing rules and decides whether a URL should bypass the picker.
final class RulesStore: ObservableObject {
    static let shared = RulesStore()

    @Published var rules: [Rule] = []

    private let key = "routingRules"
    private let persists: Bool

    init(persists: Bool = true) {
        self.persists = persists
        if persists { load() }
    }

    /// In-memory store for previews/snapshots (never written to disk).
    init(previewRules: [Rule]) {
        self.persists = false
        self.rules = previewRules
    }

    /// First enabled rule (in order) that matches the URL, if any.
    func firstMatch(for url: URL) -> Rule? {
        rules.first { $0.matches(url) }
    }

    // MARK: - Editing

    func add(browserID: String) {
        rules.append(Rule(pattern: "", browserID: browserID))
        save()
    }

    /// Create a rule from the picker's "remember this site". Prepended so it takes priority,
    /// and de-duplicated so repeated picks don't pile up identical rules.
    func addRule(pattern: String, browserID: String) {
        guard !pattern.isEmpty else { return }
        if let index = rules.firstIndex(where: { $0.pattern.caseInsensitiveCompare(pattern) == .orderedSame }) {
            rules[index].browserID = browserID
            rules[index].enabled = true
        } else {
            rules.insert(Rule(pattern: pattern, browserID: browserID), at: 0)
        }
        save()
    }

    func remove(_ id: String) {
        rules.removeAll { $0.id == id }
        save()
    }

    func move(_ id: String, by delta: Int) {
        guard let index = rules.firstIndex(where: { $0.id == id }) else { return }
        let target = index + delta
        guard rules.indices.contains(target) else { return }
        rules.swapAt(index, target)
        save()
    }

    func updatePattern(_ id: String, _ text: String) { mutate(id) { $0.pattern = text } }
    func setBrowser(_ id: String, _ browserID: String) { mutate(id) { $0.browserID = browserID } }
    func setEnabled(_ id: String, _ on: Bool) { mutate(id) { $0.enabled = on } }

    private func mutate(_ id: String, _ change: (inout Rule) -> Void) {
        guard let index = rules.firstIndex(where: { $0.id == id }) else { return }
        change(&rules[index])
        save()
    }

    // MARK: - Persistence

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([Rule].self, from: data) else { return }
        rules = decoded
    }

    private func save() {
        guard persists else { return }
        if let data = try? JSONEncoder().encode(rules) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

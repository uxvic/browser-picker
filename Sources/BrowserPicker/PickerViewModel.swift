import SwiftUI

/// Drives the picker UI and bridges keyboard events (handled in AppKit) to the view.
final class PickerViewModel: ObservableObject {
    struct Suggestion {
        let browser: Browser
        let count: Int
    }

    let url: URL
    let browsers: [Browser]
    let host: String?
    let suggestion: Suggestion?
    let showKeyboardHint: Bool
    let layout: PickerLayout

    @Published var highlighted: Int = 0
    @Published var isPrivate: Bool = false
    @Published var remember: Bool = false
    @Published var suggestionVisible: Bool

    /// (browser, openPrivately, rememberAsRule)
    private let onChoose: (Browser, Bool, Bool) -> Void
    private let onCancel: () -> Void
    private let onDismissSuggestion: () -> Void

    init(url: URL,
         browsers: [Browser],
         initialHighlight: Int = 0,
         suggestion: Suggestion? = nil,
         showKeyboardHint: Bool = false,
         layout: PickerLayout = .horizontal,
         onChoose: @escaping (Browser, Bool, Bool) -> Void,
         onCancel: @escaping () -> Void,
         onDismissSuggestion: @escaping () -> Void = {}) {
        self.url = url
        self.browsers = browsers
        self.host = url.host.map { $0.hasPrefix("www.") ? String($0.dropFirst(4)) : $0 }
        self.suggestion = suggestion
        self.suggestionVisible = suggestion != nil
        self.showKeyboardHint = showKeyboardHint
        self.layout = layout
        self.highlighted = browsers.indices.contains(initialHighlight) ? initialHighlight : 0
        self.onChoose = onChoose
        self.onCancel = onCancel
        self.onDismissSuggestion = onDismissSuggestion
    }

    // MARK: Selection

    func choose(_ browser: Browser, forcePrivate: Bool = false) {
        onChoose(browser, isPrivate || forcePrivate, remember)
    }

    func cancel() { onCancel() }
    func togglePrivate() { isPrivate.toggle() }

    func confirmHighlighted(forcePrivate: Bool = false) {
        guard browsers.indices.contains(highlighted) else { return }
        choose(browsers[highlighted], forcePrivate: forcePrivate)
    }

    /// 1-based number keys.
    func chooseNumber(_ n: Int, forcePrivate: Bool = false) {
        let index = n - 1
        guard browsers.indices.contains(index) else { return }
        choose(browsers[index], forcePrivate: forcePrivate)
    }

    func highlightByLetter(_ character: Character) {
        let prefix = String(character).lowercased()
        if let index = browsers.firstIndex(where: { $0.name.lowercased().hasPrefix(prefix) }) {
            highlighted = index
        }
    }

    // MARK: Suggestion

    /// "Always" — open in the suggested browser and write the rule (remember = true).
    func acceptSuggestion() {
        guard let suggestion else { return }
        onChoose(suggestion.browser, isPrivate, true)
    }

    /// Dismiss the banner but keep the picker open so the user can still choose manually.
    func hideSuggestion() {
        onDismissSuggestion()
        suggestionVisible = false
    }

    // MARK: Movement (wraps)

    func moveNext() {
        guard !browsers.isEmpty else { return }
        highlighted = (highlighted + 1) % browsers.count
    }

    func movePrevious() {
        guard !browsers.isEmpty else { return }
        highlighted = (highlighted - 1 + browsers.count) % browsers.count
    }
}

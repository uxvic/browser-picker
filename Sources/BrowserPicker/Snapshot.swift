import SwiftUI
import AppKit

/// Development helper: render any of the app's surfaces to a PNG offscreen, for visual
/// verification without screen-recording permission. Invoked via
/// `BrowserPicker --render <name> <out.png>` where name ∈
/// picker, picker-dark, settings, settings-dark, onboarding, onboarding-dark, appicon.
enum Snapshot {
    @MainActor
    static func render(_ name: String, to path: String) {
        let store = BrowserStore.shared
        switch name {
        case "appicon":
            write(AnyView(AppIconView()), to: path, scale: 1, dark: false, backdrop: .clear, pad: 0)
        case "settings":
            write(AnyView(SettingsContent(store: store, rules: sampleRules(store))), to: path, scale: 2, dark: false, backdrop: Color(white: 0.90), pad: 0)
        case "settings-dark":
            write(AnyView(SettingsContent(store: store, rules: sampleRules(store))), to: path, scale: 2, dark: true, backdrop: Color(white: 0.12), pad: 0)
        case "onboarding":
            write(AnyView(OnboardingView(store: store, onDone: {})), to: path, scale: 2, dark: false, backdrop: Color(white: 0.90), pad: 0)
        case "onboarding-dark":
            write(AnyView(OnboardingView(store: store, onDone: {})), to: path, scale: 2, dark: true, backdrop: Color(white: 0.12), pad: 0)
        case "picker-dark":
            write(pickerCard(store), to: path, scale: 2, dark: true, backdrop: Color(white: 0.10), pad: 40)
        case "picker-vertical":
            write(pickerCard(store, layout: .vertical), to: path, scale: 2, dark: false, backdrop: Color(white: 0.88), pad: 40)
        case "picker-curved":
            write(pickerCard(store, layout: .curved), to: path, scale: 2, dark: false, backdrop: Color(white: 0.88), pad: 40)
        default: // "picker"
            write(pickerCard(store), to: path, scale: 2, dark: false, backdrop: Color(white: 0.88), pad: 40)
        }
    }

    @MainActor
    private static func sampleRules(_ store: BrowserStore) -> RulesStore {
        let browsers = store.enabled
        let first = browsers.first?.id ?? ""
        let second = (browsers.count > 1 ? browsers[1].id : first)
        return RulesStore(previewRules: [
            Rule(pattern: "*.figma.com", browserID: first),
            Rule(pattern: "github.com", browserID: second),
        ])
    }

    @MainActor
    private static func pickerCard(_ store: BrowserStore, layout: PickerLayout = .horizontal) -> AnyView {
        let url = URL(string: "https://github.com/anthropics/anthropic-sdk-python/pull/1234")!
        let browsers = store.enabled
        let model = PickerViewModel(
            url: url,
            browsers: browsers,
            initialHighlight: min(2, max(browsers.count - 1, 0)),
            suggestion: browsers.first.map { PickerViewModel.Suggestion(browser: $0, count: 4) },
            showKeyboardHint: true,
            layout: layout,
            onChoose: { _, _, _ in }, onCancel: {}
        )
        return AnyView(
            PickerView(model: model)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        )
    }

    @MainActor
    private static func write(_ view: AnyView, to path: String, scale: CGFloat, dark: Bool, backdrop: Color, pad: CGFloat) {
        let content = view
            .padding(pad)
            .background(backdrop)
            .environment(\.colorScheme, dark ? .dark : .light)
        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            FileHandle.standardError.write(Data("render failed for \(path)\n".utf8))
            return
        }
        try? png.write(to: URL(fileURLWithPath: path))
        FileHandle.standardError.write(Data("wrote \(path)\n".utf8))
    }
}

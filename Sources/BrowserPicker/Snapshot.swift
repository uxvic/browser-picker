import SwiftUI
import AppKit

/// Development helper: render any of the app's surfaces to a PNG offscreen, for visual
/// verification without screen-recording permission. Invoked via
/// `BrowserPicker --render <name> <out.png>` where name ∈
/// picker, picker-dark, settings, settings-dark, onboarding, onboarding-dark, appicon, or
/// dial:<options>, e.g. `dial:dark,n=9,hover=3,t=160` (see `dialCard`).
enum Snapshot {
    @MainActor
    static func render(_ name: String, to path: String) {
        let store = BrowserStore.shared
        if name.hasPrefix("dial:") {
            let options = name.dropFirst(5).split(separator: ",").map(String.init)
            let dark = options.contains("dark")
            write(dialCard(store, options), to: path, scale: 2, dark: dark, backdrop: Color(white: dark ? 0.16 : 0.86), pad: 0)
            return
        }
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

    /// One still of the dial. Options: n=browsers, hover=segment (1 up), t=ms since opening began,
    /// close=percent, on=control (1 to 3), host=address, plus habit, copied, private, remember, http.
    @MainActor
    private static func dialCard(_ store: BrowserStore, _ options: [String]) -> AnyView {
        func value(_ key: String) -> String? { options.first { $0.hasPrefix(key + "=") }.map { String($0.dropFirst(key.count + 1)) } }
        func number(_ key: String) -> Int? { value(key).flatMap(Int.init) }
        // Enabled ones first, then the rest, so any count can be drawn.
        let all = store.enabled + store.items.map(\.browser).filter { !store.enabled.contains($0) }
        let browsers = number("n").map { Array(all.prefix($0)) } ?? store.enabled
        let host = value("host") ?? "github.com"
        let hover = number("hover").map { $0 - 1 }
        let model = PickerViewModel(
            url: URL(string: "\(options.contains("http") ? "http" : "https")://\(host)/a")!,
            browsers: browsers, initialHighlight: hover ?? 0,
            suggestion: options.contains("habit") ? browsers.first.map { .init(browser: $0, count: 4) } : nil,
            layout: .dial, onChoose: { _, _, _ in }, onCancel: {})
        var scene = DialEngine(model: model).scene
        scene.open = Double(number("t") ?? 600) / 1000
        scene.close = Double(number("close") ?? 0) / 100
        if scene.close > 0 { scene.picked = hover }
        scene.isPrivate = options.contains("private")
        scene.remember = options.contains("remember")
        if let hover { scene.message = .browser(hover) }
        if let control = number("on").flatMap({ DialControl(rawValue: $0 - 1) }) {
            scene.message = .control(control)
            scene.controlGlow[control.rawValue] = 1
        }
        if options.contains("copied") { scene.message = .copied; scene.tick = 1 }
        let size = DialMetrics.contentSize(withHabit: model.suggestion != nil)
        return AnyView(DialCanvas(scene: scene).frame(width: size.width, height: size.height))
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

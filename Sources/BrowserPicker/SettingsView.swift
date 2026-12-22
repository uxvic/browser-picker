import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Settings window: a scrollable container around the settings content.
struct SettingsView: View {
    @ObservedObject var store: BrowserStore
    @ObservedObject var rules: RulesStore
    var body: some View {
        ScrollView { SettingsContent(store: store, rules: rules) }
            .frame(width: 480, height: 640)
    }
}

/// Settings content: routing rules, which browsers appear (and order), launch at login,
/// and About. Kept separate from the ScrollView so it can be rendered standalone.
struct SettingsContent: View {
    @ObservedObject var store: BrowserStore
    @ObservedObject var rules: RulesStore
    @ObservedObject private var prefs = Preferences.shared
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var isDefault = DefaultBrowserService.isDefault

    private var rulesSummary: String {
        let n = rules.rules.count
        return n == 0 ? "none" : "\(n) rule\(n == 1 ? "" : "s")"
    }
    private var browsersSummary: String {
        "\(store.items.filter(\.isEnabled).count) of \(store.items.count) shown"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header
            SectionCard(title: "Rules", footnote: "Matching links open directly in that browser. Everything else shows the picker.",
                        collapsible: true, summary: rulesSummary) {
                rulesList
            }
            SectionCard(title: "Browsers", footnote: "Shown in the picker, top to bottom. Drag to reorder; turn off any you don't want offered.",
                        collapsible: true, summary: browsersSummary) {
                browsersList
            }
            SectionCard(title: "General") {
                generalRows
            }
            SectionCard(title: "About") {
                aboutRows
            }
        }
        .padding(24)
        .frame(width: 480)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.triangle.branch")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 1) {
                Text("Browser Picker").font(.system(size: 17, weight: .semibold))
                Text("Choose where each link opens").font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Rules

    private var ruleRows: some View {
        VStack(spacing: 0) {
            if rules.rules.isEmpty {
                Text("No rules yet — every link shows the picker.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else {
                ForEach(Array(rules.rules.enumerated()), id: \.element.id) { index, rule in
                    if index > 0 { Divider() }
                    RuleRow(rule: rule, browsers: store.items.map(\.browser), rules: rules)
                }
            }
        }
    }

    @ViewBuilder private var rulesList: some View {
        if rules.rules.count > 5 {
            ScrollView { ruleRows }.frame(height: 230)
        } else {
            ruleRows
        }
        Divider()
        Button {
            rules.add(browserID: store.items.first?.id ?? "")
        } label: {
            Label("Add rule", systemImage: "plus")
        }
        .buttonStyle(.borderless)
        .font(.system(size: 12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
    }

    // MARK: Browsers

    private var browserRows: some View {
        VStack(spacing: 0) {
            ForEach(Array(store.items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Divider() }
                BrowserRow(item: item,
                           place: place(of: item),
                           isFirst: index == 0,
                           isLast: index == store.items.count - 1,
                           store: store)
            }
        }
    }

    /// Where a browser sits in the picker, which is also the number key that opens it.
    private func place(of item: BrowserItem) -> Int? {
        store.items.filter(\.isEnabled).firstIndex { $0.id == item.id }.map { $0 + 1 }
    }

    @ViewBuilder private var browsersList: some View {
        if store.items.count > 6 {
            ScrollView { browserRows }.frame(height: 252)
        } else {
            browserRows
        }
    }

    // MARK: General / About

    private var generalRows: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Picker layout").font(.system(size: 13)).fixedSize()
                Spacer()
                Picker("", selection: Binding(get: { prefs.pickerLayout },
                                              set: { prefs.pickerLayout = $0 })) {
                    ForEach(PickerLayout.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            .padding(.vertical, 8)

            Divider()

            HStack {
                Text("Launch at login").font(.system(size: 13))
                Spacer()
                Toggle("", isOn: Binding(get: { launchAtLogin },
                                         set: { launchAtLogin = $0; LaunchAtLogin.set($0) }))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
            }
            .padding(.vertical, 8)

            Divider()

            HStack {
                Text("Default browser").font(.system(size: 13))
                Spacer()
                if isDefault {
                    Label("Browser Picker", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 12)).foregroundStyle(.green)
                } else {
                    Button("Set as default…") {
                        DefaultBrowserService.setAsDefault { isDefault = $0 }
                    }
                }
            }
            .padding(.vertical, 8)
        }
    }

    private var aboutRows: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Version").font(.system(size: 13))
                Spacer()
                Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—")
                    .font(.system(size: 13)).foregroundStyle(.secondary)
            }
            Text("No link data ever leaves your Mac. Browser Picker makes no network connections.")
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
    }
}

/// One browser row: icon, name, drag-to-reorder, and an on/off switch.
private struct BrowserRow: View {
    let item: BrowserItem
    /// Nil while the browser is turned off.
    let place: Int?
    let isFirst: Bool
    let isLast: Bool
    let store: BrowserStore

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .help("Drag to reorder")
            Text(place.map(String.init) ?? "")
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 16)
                .help(place.map { $0 <= 9 ? "Press \($0) to open it from the picker" : "" } ?? "")
            Image(nsImage: item.browser.icon).resizable().frame(width: 22, height: 22)
            Text(item.browser.name)
                .font(.system(size: 13))
                .foregroundStyle(item.isEnabled ? .primary : .secondary)
            Spacer()
            // Up/down kept as a reliable fallback alongside drag-to-reorder.
            HStack(spacing: 2) {
                Button { store.move(item.id, by: -1) } label: { Image(systemName: "chevron.up") }
                    .disabled(isFirst)
                Button { store.move(item.id, by: 1) } label: { Image(systemName: "chevron.down") }
                    .disabled(isLast)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.tertiary)
            .font(.system(size: 10))

            Toggle("", isOn: Binding(get: { item.isEnabled }, set: { store.setEnabled(item.id, $0) }))
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        .onDrag { NSItemProvider(object: item.id as NSString) }
        .onDrop(of: [.text], delegate: BrowserDropDelegate(targetID: item.id, store: store))
    }
}

/// Reorders the dragged browser to the dropped-on row's position.
private struct BrowserDropDelegate: DropDelegate {
    let targetID: String
    let store: BrowserStore

    func performDrop(info: DropInfo) -> Bool {
        guard let provider = info.itemProviders(for: [.text]).first else { return false }
        provider.loadObject(ofClass: NSString.self) { object, _ in
            guard let draggedID = object as? String else { return }
            DispatchQueue.main.async { store.reorder(draggedID, toIndexOf: targetID) }
        }
        return true
    }

    func validateDrop(info: DropInfo) -> Bool { true }
}

/// One routing rule: an editable pattern, a target-browser menu, on/off, and delete.
private struct RuleRow: View {
    let rule: Rule
    let browsers: [Browser]
    @ObservedObject var rules: RulesStore

    private var currentBrowser: Browser? { browsers.first { $0.id == rule.browserID } }

    var body: some View {
        HStack(spacing: 8) {
            TextField("example.com or *.figma.com",
                      text: Binding(get: { rule.pattern },
                                    set: { rules.updatePattern(rule.id, $0) }))
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12))
                .frame(maxWidth: 180)

            Image(systemName: "arrow.right")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)

            Menu {
                ForEach(browsers) { browser in
                    Button { rules.setBrowser(rule.id, browser.id) } label: { Text(browser.name) }
                }
            } label: {
                HStack(spacing: 4) {
                    if let currentBrowser {
                        Image(nsImage: resizedIcon(currentBrowser.icon, 16))
                    }
                    Text(currentBrowser?.name ?? "Choose…").font(.system(size: 12))
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Spacer()

            Toggle("", isOn: Binding(get: { rule.enabled }, set: { rules.setEnabled(rule.id, $0) }))
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)

            Button { rules.remove(rule.id) } label: { Image(systemName: "trash") }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .font(.system(size: 11))
        }
        .padding(.vertical, 6)
    }
}

/// A titled, rounded settings group — optionally collapsible to keep the page compact.
private struct SectionCard<Content: View>: View {
    let title: String
    var footnote: String? = nil
    var collapsible: Bool = false
    var summary: String? = nil
    @ViewBuilder var content: Content

    @State private var expanded = true

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if collapsible {
                Button { withAnimation(.easeInOut(duration: 0.16)) { expanded.toggle() } } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(expanded ? 90 : 0))
                        Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                        if !expanded, let summary {
                            Text("· \(summary)").font(.system(size: 11)).foregroundStyle(.tertiary)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
            }

            if expanded || !collapsible {
                VStack(spacing: 0) { content }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.05)))
                if let footnote {
                    Text(footnote).font(.system(size: 11)).foregroundStyle(.tertiary)
                }
            }
        }
    }
}

/// Draw an NSImage at a specific point size. SwiftUI `Image(nsImage:).resizable().frame()`
/// is not honored inside a Menu label (it renders at the icon's native size), so we hand it
/// an image that is already the right size.
private func resizedIcon(_ image: NSImage, _ side: CGFloat) -> NSImage {
    let result = NSImage(size: NSSize(width: side, height: side))
    result.lockFocus()
    image.draw(in: NSRect(x: 0, y: 0, width: side, height: side),
               from: .zero, operation: .sourceOver, fraction: 1)
    result.unlockFocus()
    return result
}

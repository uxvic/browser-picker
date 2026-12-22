import SwiftUI
import AppKit

/// The picker: destination URL, an optional "make this a rule?" suggestion, a grid of
/// browser choices, a private toggle, a close button, remember-this-site, keyboard hints.
struct PickerView: View {
    @ObservedObject var model: PickerViewModel

    var body: some View {
        VStack(spacing: 12) {
            URLHeader(url: model.url, isPrivate: model.isPrivate)

            if model.suggestionVisible, let suggestion = model.suggestion {
                suggestionBanner(suggestion)
            }

            browserLayout

            if let host = model.host, !model.suggestionVisible {
                Toggle(isOn: $model.remember) { Text("Remember \(host)").font(.system(size: 11)) }
                    .toggleStyle(.checkbox)
                    .controlSize(.small)
                    .foregroundStyle(.secondary)
                    .help("Always open \(host) in the browser you pick")
            }

            if model.showKeyboardHint {
                Text("1–\(min(model.browsers.count, 9)) to pick   ·   ⇧ for private   ·   esc to cancel")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .frame(minWidth: 240)
        .background(WindowDragView())
        .overlay(alignment: .topLeading) { privateToggle }
        .overlay(alignment: .topTrailing) { closeButton }
    }

    // MARK: Browser layouts

    @ViewBuilder private var browserLayout: some View {
        switch model.layout {
        case .horizontal: horizontalGrid
        case .vertical: verticalList
        case .curved: curvedArc
        case .dial: EmptyView() // drawn by DialView, which replaces this whole card
        }
    }

    private var columnCount: Int {
        let n = model.browsers.count
        if n <= 5 { return max(n, 1) }
        return min(5, Int((Double(n) / 2.0).rounded(.up)))
    }

    private var horizontalGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(84), spacing: 6, alignment: .top),
                                 count: columnCount),
                  spacing: 8) {
            ForEach(Array(model.browsers.enumerated()), id: \.element.id) { index, browser in
                cell(index, browser)
            }
        }
    }

    /// Icons on a gentle arch — the middle raised, the ends lower.
    private var curvedArc: some View {
        HStack(alignment: .center, spacing: 6) {
            ForEach(Array(model.browsers.enumerated()), id: \.element.id) { index, browser in
                cell(index, browser)
                    .offset(y: archOffset(index, model.browsers.count))
            }
        }
        .padding(.top, archAmplitude)
    }

    /// A stacked list — icon + name + number, top to bottom.
    private var verticalList: some View {
        VStack(spacing: 4) {
            ForEach(Array(model.browsers.enumerated()), id: \.element.id) { index, browser in
                let on = index == model.highlighted
                HStack(spacing: 10) {
                    Image(nsImage: browser.icon).resizable().frame(width: 26, height: 26)
                    Text(browser.name).font(.system(size: 13, weight: on ? .medium : .regular))
                    Spacer()
                    NumberBadge(number: index + 1, isHighlighted: on)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(on ? Color.accentColor.opacity(0.16) : .clear))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.accentColor.opacity(on ? 0.45 : 0), lineWidth: 1))
                .contentShape(Rectangle())
                .onTapGesture {
                    Haptics.select()
                    model.choose(browser, forcePrivate: NSEvent.modifierFlags.contains(.shift))
                }
                .onHover { hovering in if hovering { Haptics.hover(); model.highlighted = index } }
                .accessibilityLabel("Open in \(browser.name)")
                .accessibilityHint("Shortcut \(index + 1)")
            }
        }
        .frame(width: 264)
    }

    private func cell(_ index: Int, _ browser: Browser) -> some View {
        BrowserCell(browser: browser, number: index + 1, isHighlighted: index == model.highlighted)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .onTapGesture {
                Haptics.select()
                model.choose(browser, forcePrivate: NSEvent.modifierFlags.contains(.shift))
            }
            .onHover { hovering in if hovering { Haptics.hover(); model.highlighted = index } }
            .accessibilityLabel("Open in \(browser.name)")
            .accessibilityHint("Shortcut \(index + 1)")
    }

    private let archAmplitude: CGFloat = 26
    private func archOffset(_ i: Int, _ n: Int) -> CGFloat {
        guard n > 1 else { return 0 }
        let u = Double(i) / Double(n - 1) - 0.5
        return -archAmplitude * CGFloat(cos(u * .pi))
    }

    // MARK: Suggestion banner

    private func suggestionBanner(_ suggestion: PickerViewModel.Suggestion) -> some View {
        HStack(spacing: 8) {
            Image(nsImage: suggestion.browser.icon).resizable().frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text("Always open \(model.host ?? "this site") in \(suggestion.browser.name)?")
                    .font(.system(size: 11, weight: .medium)).lineLimit(1)
                Text("You've chosen it \(suggestion.count) times here")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 6)
            Button("Always") { model.acceptSuggestion() }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
            Button { model.hideSuggestion() } label: {
                Image(systemName: "xmark").font(.system(size: 8, weight: .bold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("Not now")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.accentColor.opacity(0.12)))
        .frame(maxWidth: 360)
    }

    // MARK: Corner controls

    private var privateToggle: some View {
        Button(action: { model.togglePrivate() }) {
            Image(systemName: "eyeglasses")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(model.isPrivate ? Color.white : Color.secondary)
                .frame(width: 24, height: 18)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(model.isPrivate ? Color.accentColor : Color.primary.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
        .help("Open in a private window (or hold ⇧ when choosing)")
        .accessibilityLabel("Private window")
        .padding(8)
    }

    private var closeButton: some View {
        Button(action: { model.cancel() }) {
            Image(systemName: "xmark")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.secondary)
                .frame(width: 18, height: 18)
                .background(Circle().fill(Color.primary.opacity(0.08)))
        }
        .buttonStyle(.plain)
        .help("Close (Esc)")
        .accessibilityLabel("Close")
        .padding(8)
    }
}

/// Shows where the link will go — host emphasized (with a lock for https), full URL dimmed.
private struct URLHeader: View {
    let url: URL
    let isPrivate: Bool

    private var host: String {
        var h = url.host ?? url.absoluteString
        if h.hasPrefix("www.") { h.removeFirst(4) }
        return h
    }

    var body: some View {
        VStack(spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: url.scheme == "https" ? "lock.fill" : "globe")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                Text(host)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                if isPrivate {
                    Text("Private")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.accentColor.opacity(0.15)))
                }
            }
            Text(url.absoluteString)
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .frame(maxWidth: 360)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Link to \(host)")
    }
}

/// One browser: icon, name, and a number badge for keyboard selection.
private struct BrowserCell: View {
    let browser: Browser
    let number: Int
    let isHighlighted: Bool

    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: browser.icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 50, height: 50)
            Text(browser.name)
                .font(.system(size: 11, weight: isHighlighted ? .medium : .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 72)
        }
        .padding(.top, 12)
        .padding(.bottom, 9)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isHighlighted ? Color.accentColor.opacity(0.16) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(isHighlighted ? 0.45 : 0), lineWidth: 1)
        )
        .overlay(alignment: .topTrailing) { NumberBadge(number: number, isHighlighted: isHighlighted) }
        .animation(.easeOut(duration: 0.12), value: isHighlighted)
    }
}

/// Small keyboard-hint badge (1–9) in the corner of each cell.
private struct NumberBadge: View {
    let number: Int
    let isHighlighted: Bool

    var body: some View {
        if number <= 9 {
            Text("\(number)")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(isHighlighted ? Color.white : Color.secondary)
                .frame(width: 15, height: 15)
                .background(
                    Circle().fill(isHighlighted ? Color.accentColor : Color.primary.opacity(0.07))
                )
                .padding(5)
        }
    }
}

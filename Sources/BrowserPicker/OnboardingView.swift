import SwiftUI

/// First-run welcome: explains the app, lets the user make it the default browser,
/// and previews the browsers it found.
struct OnboardingView: View {
    @ObservedObject var store: BrowserStore
    var onDone: () -> Void
    @State private var isDefault = DefaultBrowserService.isDefault

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.42, green: 0.36, blue: 0.95),
                                                  Color(red: 0.28, green: 0.56, blue: 0.99)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 84, height: 84)
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 42, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(spacing: 6) {
                Text("Pick a browser for every link")
                    .font(.system(size: 20, weight: .semibold))
                Text("Browser Picker sits between your links and your browsers. Click a link anywhere, and choose where it opens.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)
            }

            if !store.enabled.isEmpty {
                HStack(spacing: 14) {
                    ForEach(Array(store.enabled.prefix(8))) { browser in
                        VStack(spacing: 5) {
                            Image(nsImage: browser.icon).resizable().frame(width: 40, height: 40)
                            Text(browser.name).font(.system(size: 10)).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            VStack(spacing: 8) {
                if isDefault {
                    Label("Browser Picker is your default browser", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.green)
                } else {
                    Button {
                        DefaultBrowserService.setAsDefault { isDefault = $0 }
                    } label: {
                        Text("Set as default browser").frame(maxWidth: 240)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    Text("macOS will ask you to confirm.")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }

            Button("Done", action: onDone)
                .buttonStyle(.bordered)
                .controlSize(.large)
        }
        .padding(36)
        .frame(width: 480)
    }
}

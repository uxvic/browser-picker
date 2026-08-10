import SwiftUI

/// The app icon, drawn in SwiftUI so it can be rendered to .icns at build time.
/// Gradient squircle + the same branch glyph used in the menu bar, for a cohesive identity.
struct AppIconView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 184, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.42, green: 0.36, blue: 0.95),
                                 Color(red: 0.28, green: 0.56, blue: 0.99)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.18), radius: 22, y: 14)
            Image(systemName: "arrow.triangle.branch")
                .font(.system(size: 410, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: 1024, height: 1024)
    }
}

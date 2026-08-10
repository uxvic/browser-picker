import SwiftUI
import AppKit

/// A transparent layer that lets the user drag the whole panel by its empty background.
///
/// Uses a SwiftUI drag gesture (which fires reliably) that repositions the host NSWindow
/// directly, rather than relying on AppKit window-background dragging — that doesn't get
/// mouse events reliably through the SwiftUI hosting view. Interactive controls layered on
/// top (browser cells, the close/private buttons) keep their own clicks; only empty
/// background starts a drag.
///
/// The window is moved by the *screen-space* mouse delta (`NSEvent.mouseLocation`), which is
/// independent of the window's own position — so following the cursor never feeds back on
/// itself, and the grabbed point stays under the pointer.
struct WindowDragView: View {
    @State private var holder = WindowHolder()
    @State private var startMouse: NSPoint?
    @State private var startOrigin: NSPoint?

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .background(WindowReader(holder: holder))
            .gesture(
                DragGesture(minimumDistance: 2, coordinateSpace: .global)
                    .onChanged { _ in
                        guard let window = holder.window else { return }
                        let mouse = NSEvent.mouseLocation
                        if startMouse == nil {
                            startMouse = mouse
                            startOrigin = window.frame.origin
                        }
                        guard let startMouse, let startOrigin else { return }
                        window.setFrameOrigin(NSPoint(
                            x: startOrigin.x + (mouse.x - startMouse.x),
                            y: startOrigin.y + (mouse.y - startMouse.y)
                        ))
                    }
                    .onEnded { _ in
                        startMouse = nil
                        startOrigin = nil
                    }
            )
    }
}

/// Holds a weak reference to the panel so the drag gesture can move it.
private final class WindowHolder {
    weak var window: NSWindow?
}

/// Captures the NSWindow that hosts the SwiftUI content.
private struct WindowReader: NSViewRepresentable {
    let holder: WindowHolder
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { holder.window = view.window }
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { holder.window = nsView.window }
    }
}

#if os(macOS)
import AppKit
import SwiftUI

/// Settings scenes ignore `windowToolbarStyle` and center toolbar items below the title.
struct UnifiedToolbarWindowStyle: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowStylingView {
        WindowStylingView()
    }

    func updateNSView(_ nsView: WindowStylingView, context: Context) {}

    final class WindowStylingView: NSView {
        private var toolbarStyleObservation: NSKeyValueObservation?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            toolbarStyleObservation = window?.observe(\.toolbarStyle, options: [.initial, .new]) { window, _ in
                MainActor.assumeIsolated {
                    if window.toolbarStyle != .unified {
                        window.toolbarStyle = .unified
                    }
                }
            }
        }
    }
}
#endif

import Planner
import SwiftUI

struct PermissionRefreshModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    let center: PermissionCenter

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase, initial: true) { _, phase in
                guard phase == .active else { return }
                refresh()
            }
            #if os(macOS)
            // scenePhase stays active on the Mac while another app, such as System Settings, is in front.
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                refresh()
            }
            #endif
    }

    private func refresh() {
        Task {
            await center.refresh()
        }
    }
}

extension View {
    func refreshesPermissions(of center: PermissionCenter) -> some View {
        modifier(PermissionRefreshModifier(center: center))
    }
}

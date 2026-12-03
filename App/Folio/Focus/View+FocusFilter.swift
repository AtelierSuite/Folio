import Planner
import SwiftUI

extension View {
    func followsFocusFilter(_ store: CalendarStore) -> some View {
        modifier(FocusFilterFollower(store: store))
    }
}

private struct FocusFilterFollower: ViewModifier {
    let store: CalendarStore
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(for: FocusFilterStorage.didChangeNotification)) { _ in
                store.reloadFocusFilter()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    store.reloadFocusFilter()
                }
            }
    }
}

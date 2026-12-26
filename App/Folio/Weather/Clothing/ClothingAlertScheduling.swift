import Planner
import SwiftUI

private struct ClothingAlertScheduling: ViewModifier {
    let store: WeatherStore
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(ClothingAlertSettings.isEnabledKey) private var isEnabled = false
    @AppStorage(ClothingAlertSettings.minutesKey) private var minutes = ClothingAlertSettings.defaultMinutes

    func body(content: Content) -> some View {
        content
            .task(id: Key(isEnabled: isEnabled && store.isEnabled, minutes: minutes, revision: store.revision)) {
                await ClothingAlertScheduler.reschedule(store)
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .background, isEnabled else { return }
                #if os(iOS)
                let backgroundTask = BackgroundTask(name: "Clothing.Alerts")
                #endif
                Task {
                    await ClothingAlertScheduler.reschedule(store)
                    #if os(iOS)
                    backgroundTask.end()
                    #endif
                }
            }
    }

    private struct Key: Equatable {
        let isEnabled: Bool
        let minutes: Int
        let revision: Int
    }
}

extension View {
    func schedulesClothingAlerts(_ store: WeatherStore) -> some View {
        modifier(ClothingAlertScheduling(store: store))
    }
}

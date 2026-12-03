import Planner
import SwiftUI

struct ClothingGuidePopover: View {
    @Environment(WeatherStore.self) private var store
    @Environment(\.calendar) private var calendar
    let weather: WeatherDay
    let attribution: WeatherAttribution?
    @State private var guide: ClothingGuide?

    var body: some View {
        Group {
            if let guide = guide ?? ClothingAdvisor(calendar: calendar).guide(for: weather) {
                ClothingGuideCard(guide: guide, attribution: attribution)
            }
        }
        .task(id: store.revision) {
            guide = await store.clothingGuide(for: weather, calendar: calendar)
        }
    }
}

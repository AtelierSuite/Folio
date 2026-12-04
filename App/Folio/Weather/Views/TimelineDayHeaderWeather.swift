import Planner
import SwiftUI

struct TimelineDayHeaderWeather: View {
    @Environment(\.weatherSnapshot) private var snapshot
    @Environment(\.calendar) private var calendar
    let dayStart: Date
    var font: Font = DailyWeatherBadge.compactFont
    var dropsTemperaturesToFit = false
    @State private var isShowingGuide = false

    var body: some View {
        if let day = snapshot.day(startingAt: dayStart), let daily = day.daily {
            let hasGuide = ClothingAdvisor(calendar: calendar).guide(for: day) != nil
            Button {
                isShowingGuide = true
            } label: {
                badge(daily)
            }
            .buttonStyle(.plain)
            .disabled(!hasGuide)
            .accessibilityHint(String(localized: "Guide.Hint", table: "Clothing"))
            .accessibilityIdentifier("DayHeaderWeather")
            .popover(isPresented: $isShowingGuide) {
                ClothingGuidePopover(weather: day, attribution: snapshot.attribution)
                    .presentationCompactAdaptation(.popover)
            }
        }
    }

    @ViewBuilder
    private func badge(_ daily: DailyWeather) -> some View {
        if dropsTemperaturesToFit {
            ViewThatFits(in: .horizontal) {
                DailyWeatherBadge(daily: daily, font: font)
                DailyWeatherBadge(daily: daily, font: font, showsTemperatures: false)
            }
        } else {
            DailyWeatherBadge(daily: daily, font: font)
        }
    }
}

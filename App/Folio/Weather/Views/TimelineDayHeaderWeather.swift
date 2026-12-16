import Planner
import SwiftUI

struct TimelineDayHeaderWeather: View {
    @Environment(\.weatherSnapshot) private var snapshot
    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(WeatherTimelineSettings.showsHumidityAlertsKey) private var showsHumidityAlerts = true
    let dayStart: Date
    var font: Font = DailyWeatherBadge.compactFont
    var dropsTemperaturesToFit = false
    @State private var isShowingGuide = false
    @State private var isShowingHumidity = false

    private static let fadeDuration = 0.5
    private static let initialWeatherHold: Duration = .seconds(2)
    private static let humidityHold: Duration = .seconds(3.5)
    private static let weatherHold: Duration = .seconds(5.5)

    var body: some View {
        if let day = snapshot.day(startingAt: dayStart), let daily = day.daily {
            let hasGuide = ClothingAdvisor(calendar: calendar).guide(for: day) != nil
            let humidity = showsHumidityAlerts ? snapshot.allDayHumidity[dayStart] : nil
            Button {
                isShowingGuide = true
            } label: {
                badge(daily, humidity: humidity)
            }
            .buttonStyle(.plain)
            .disabled(!hasGuide)
            .accessibilityHint(String(localized: "Guide.Hint", table: "Clothing"))
            .accessibilityIdentifier("DayHeaderWeather")
            .task(id: humidity) {
                isShowingHumidity = false
                guard humidity != nil, !reduceMotion else { return }
                var nextWeatherHold = Self.initialWeatherHold
                while !Task.isCancelled {
                    try? await Task.sleep(for: nextWeatherHold)
                    guard !Task.isCancelled else { break }
                    withAnimation(.easeInOut(duration: Self.fadeDuration)) {
                        isShowingHumidity = true
                    }
                    try? await Task.sleep(for: Self.humidityHold)
                    guard !Task.isCancelled else { break }
                    withAnimation(.easeInOut(duration: Self.fadeDuration)) {
                        isShowingHumidity = false
                    }
                    nextWeatherHold = Self.weatherHold
                }
            }
            .popover(isPresented: $isShowingGuide) {
                ClothingGuidePopover(weather: day, attribution: snapshot.attribution)
                    .presentationCompactAdaptation(.popover)
            }
        }
    }

    @ViewBuilder
    private func badge(_ daily: DailyWeather, humidity: HumidityAlert?) -> some View {
        if dropsTemperaturesToFit {
            ViewThatFits(in: .horizontal) {
                DailyWeatherBadge(
                    daily: daily, font: font, humidityAlert: humidity, showsHumidityIcon: isShowingHumidity
                )
                DailyWeatherBadge(
                    daily: daily, font: font, showsTemperatures: false,
                    humidityAlert: humidity, showsHumidityIcon: isShowingHumidity
                )
            }
        } else {
            DailyWeatherBadge(
                daily: daily, font: font, humidityAlert: humidity, showsHumidityIcon: isShowingHumidity
            )
        }
    }
}

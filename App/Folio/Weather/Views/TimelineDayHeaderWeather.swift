import Planner
import SwiftUI

struct TimelineDayHeaderWeather: View {
    @Environment(\.weatherSnapshot) private var snapshot
    @Environment(\.calendar) private var calendar
    @AppStorage(WeatherTimelineSettings.showsHumidityAlertsKey) private var showsHumidityAlerts = true
    let dayStart: Date
    var font: Font = DailyWeatherBadge.compactFont
    var dropsTemperaturesToFit = false
    @State private var isShowingGuide = false

    var body: some View {
        if let day = snapshot.day(startingAt: dayStart), let daily = day.daily {
            let hasGuide = ClothingAdvisor(calendar: calendar).guide(for: day) != nil
            let humidity = showsHumidityAlerts ? snapshot.allDayHumidity[dayStart] : nil
            Button {
                isShowingGuide = true
            } label: {
                weatherLabel(daily: daily, humidity: humidity)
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
    private func weatherLabel(daily: DailyWeather, humidity: HumidityAlert?) -> some View {
        if let alert = humidity {
            if dropsTemperaturesToFit {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 2) {
                        DailyWeatherBadge(daily: daily, font: font)
                        humidityIcon(alert, font: font)
                    }
                    HStack(spacing: 2) {
                        DailyWeatherBadge(daily: daily, font: font, showsTemperatures: false)
                        humidityIcon(alert, font: .caption2)
                    }
                    HStack(spacing: 1) {
                        DailyWeatherBadge(daily: daily, font: .caption, showsTemperatures: false)
                        humidityIcon(alert, font: DailyWeatherBadge.compactFont)
                    }
                }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 2) {
                        DailyWeatherBadge(daily: daily, font: font)
                        humidityIcon(alert, font: font)
                    }
                    VStack(spacing: 1) {
                        DailyWeatherBadge(daily: daily, font: font)
                        humidityIcon(alert, font: font)
                    }
                }
            }
        } else {
            badge(daily)
        }
    }

    private func humidityIcon(_ alert: HumidityAlert, font: Font) -> some View {
        HumidityIcon(alert: alert)
            .font(font)
            .foregroundStyle(alert.tint)
            .accessibilityLabel(alert.allDayLabel)
            .accessibilityIdentifier("AllDayHumidity")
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

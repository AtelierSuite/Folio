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
            let average = humidity == nil ? nil : averageHumidity(in: day)
            Button {
                isShowingGuide = true
            } label: {
                weatherLabel(daily: daily, humidity: humidity, averageHumidity: average)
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
    private func weatherLabel(daily: DailyWeather, humidity: HumidityAlert?, averageHumidity: Double?) -> some View {
        if let alert = humidity {
            if dropsTemperaturesToFit {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 5) {
                        DailyWeatherBadge(daily: daily, font: font)
                        humidityPill(alert, value: averageHumidity)
                    }
                    HStack(spacing: 3) {
                        DailyWeatherBadge(daily: daily, font: font, showsTemperatures: false)
                        humidityPill(alert, value: nil)
                    }
                    HStack(spacing: 2) {
                        DailyWeatherBadge(daily: daily, font: font, showsTemperatures: false)
                        humidityInline(alert, value: nil, font: .caption)
                    }
                }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 3) {
                        DailyWeatherBadge(daily: daily, font: font)
                        humidityInline(alert, value: averageHumidity, font: font)
                    }
                    VStack(spacing: 1) {
                        DailyWeatherBadge(daily: daily, font: font)
                        humidityInline(alert, value: averageHumidity, font: font)
                    }
                }
            }
        } else {
            badge(daily)
        }
    }

    private func humidityPill(_ alert: HumidityAlert, value: Double?) -> some View {
        HStack(spacing: 2) {
            HumidityIcon(alert: alert)
                .imageScale(.small)
            if let value {
                Text(WeatherFormatting.chance(value))
                    .monospacedDigit()
            }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(alert.tint)
        .padding(.horizontal, value == nil ? 4 : 5)
        .padding(.vertical, 1.5)
        .background(alert.tint.opacity(0.14), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(alert.allDayLabel)
        .accessibilityIdentifier("AllDayHumidity")
    }

    private func humidityInline(_ alert: HumidityAlert, value: Double?, font: Font) -> some View {
        HStack(spacing: 1) {
            HumidityIcon(alert: alert)
            if let value {
                Text(WeatherFormatting.chance(value))
                    .monospacedDigit()
            }
        }
        .font(font)
        .foregroundStyle(alert.tint)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(alert.allDayLabel)
        .accessibilityIdentifier("AllDayHumidity")
    }

    private func averageHumidity(in day: WeatherDay) -> Double? {
        let values = day.hourly.compactMap(\.humidity)
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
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

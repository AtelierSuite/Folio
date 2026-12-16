import Planner
import SwiftUI

extension TimelineLayer {
    static func weatherHighlights(
        _ highlights: [EventWeatherHighlight], showsRain: Bool, showsHumidity: Bool
    ) -> TimelineLayer {
        TimelineLayer(id: "weather.alerts", placement: .aboveEntries) { context in
            TimelineSlotLayout(dayCount: context.days.count, hourHeight: context.hourHeight) {
                ForEach(highlights) { highlight in
                    if let segment = context.days.segments(from: highlight.eventStart, to: highlight.eventEnd).first {
                        TimelineWeatherBadges(
                            highlight: highlight, timeZone: context.days.calendar.timeZone,
                            showsRain: showsRain, showsHumidity: showsHumidity
                        )
                        .timelineSlot(TimelineSlot(segment))
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }
}

private struct TimelineWeatherBadges: View {
    let highlight: EventWeatherHighlight
    let timeZone: TimeZone
    let showsRain: Bool
    let showsHumidity: Bool

    var body: some View {
        HStack(spacing: 1) {
            if showsRain, let chance = highlight.precipitationChance {
                badge(chance, color: .blue, icon: Image(systemName: "umbrella.fill"))
                    .accessibilityLabel(rainLabel(chance))
                    .accessibilityIdentifier("RainHighlight.\(highlight.eventID)")
            }
            if showsHumidity, let humidity = highlight.humidity, let alert = HumidityAlert(humidity) {
                badge(humidity, color: alert.tint, icon: HumidityIcon(alert: alert))
                    .accessibilityLabel(humidityLabel(humidity, alert: alert))
                    .accessibilityIdentifier("HumidityHighlight.\(highlight.eventID)")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .alignmentGuide(.top) { dimensions in dimensions[.bottom] }
        .padding(.trailing, 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
    }

    private func badge(_ value: Double, color: Color, icon: some View) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 1) {
                icon
                Text(WeatherFormatting.chance(value))
            }
            icon
        }
        .imageScale(.small)
        .lineLimit(1)
        .font(.system(size: 9, weight: .semibold))
        .monospacedDigit()
        .foregroundStyle(.white)
        .padding(.horizontal, 3)
        .padding(.vertical, 1)
        .background(color, in: Rectangle())
        .accessibilityElement(children: .ignore)
    }

    private var time: String {
        highlight.eventStart.formatted(Date.FormatStyle(time: .shortened, timeZone: timeZone))
    }

    private func humidityLabel(_ humidity: Double, alert: HumidityAlert) -> String {
        let format = alert == .high
            ? String(localized: "Humidity.High", table: "Weather")
            : String(localized: "Humidity.Low", table: "Weather")
        let label = String(format: format, WeatherFormatting.chance(humidity), time)
        return [label, highlight.placeName].compactMap { $0 }.joined(separator: ", ")
    }

    private func rainLabel(_ value: Double) -> String {
        let chance = WeatherFormatting.chance(value)
        if let place = highlight.placeName {
            return String(format: String(localized: "Accessibility.RainAtPlace", table: "Weather"), chance, time, place)
        }
        return String(format: String(localized: "Accessibility.Rain", table: "Weather"), chance, time)
    }
}

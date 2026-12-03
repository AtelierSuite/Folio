import Planner
import SwiftUI

struct ClothingGuideConditions: View {
    let guide: ClothingGuide

    var body: some View {
        HStack(spacing: 0) {
            metric(label: String(localized: "Metric.Daytime", table: "Clothing")) {
                Text(guide.compactTemperatureRange)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(guide.temperatureRange)

            if let compactHumidity = guide.compactHumidityText, let humidityText = guide.humidityText {
                separator
                metric(label: String(localized: "Metric.Humidity", table: "Clothing")) {
                    Text(compactHumidity)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(humidityText)
            }

            if let peakAQI = guide.peakAQI,
               let airQuality = guide.airQuality,
               let airQualityText = guide.airQualityText {
                separator
                metric(label: String(localized: "Metric.AirQuality", table: "Clothing")) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(airQuality.color)
                            .frame(width: 7, height: 7)
                        Text(peakAQI.formatted())
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(airQualityText)
                .accessibilityIdentifier("ClothingGuideAirQuality")
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var separator: some View {
        Divider()
            .frame(height: 22)
    }

    private func metric<Value: View>(label: String, @ViewBuilder value: () -> Value) -> some View {
        VStack(spacing: 2) {
            value()
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}

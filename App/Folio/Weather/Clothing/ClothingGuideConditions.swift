import Planner
import SwiftUI

struct ClothingGuideConditions: View {
    let guide: ClothingGuide

    var body: some View {
        if guide.humidityText != nil || guide.airQualityText != nil {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) {
                    conditions
                }
                VStack(alignment: .leading, spacing: 6) {
                    conditions
                }
            }
            .labelStyle(ClothingGuideLabelStyle())
            .font(.subheadline)
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var conditions: some View {
        if let humidityText = guide.humidityText {
            Label {
                Text(humidityText)
            } icon: {
                Image(systemName: "humidity.fill")
            }
            .fixedSize()
        }
        if let airQualityText = guide.airQualityText, let level = guide.airQuality {
            Label {
                Text(airQualityText)
            } icon: {
                Image(systemName: "circle.fill")
                    .imageScale(.small)
                    .foregroundStyle(level.color)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("ClothingGuideAirQuality")
        }
    }
}

import Planner
import SwiftUI

struct ClothingGuideCard: View {
    let guide: ClothingGuide
    let attribution: WeatherAttribution?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(String(localized: "Guide.Header", table: "Clothing"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            Label {
                Text(guide.level.title)
            } icon: {
                Image(systemName: guide.level.symbolName)
                    .foregroundStyle(.tint)
            }
            .labelStyle(ClothingGuideLabelStyle())
            .font(.title3.weight(.semibold))
            Text(guide.temperatureRange)
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            ClothingGuideConditions(guide: guide)
            Text(guide.level.advice)
                .font(.subheadline)
            if guide.swingsWidely {
                note(String(localized: "Guide.Swing", table: "Clothing"), systemImage: "thermometer.variable")
            }
            if guide.needsUmbrella {
                note(String(localized: "Guide.Umbrella", table: "Clothing"), systemImage: "umbrella.fill")
            }
            if let mask = guide.mask {
                note(mask.text, systemImage: "facemask.fill")
            }
            if let attribution {
                WeatherAttributionView(attribution: attribution, alignment: .leading)
            }
            if guide.peakAQI != nil {
                Link(
                    String(localized: "Attribution.AirQuality", table: "Clothing"),
                    destination: OpenMeteoAirQualityProvider.attributionURL
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding()
        .frame(idealWidth: 300, maxWidth: 320, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ClothingGuideCard")
    }

    private func note(_ text: String, systemImage: String) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(.secondary)
        }
        .labelStyle(ClothingGuideLabelStyle())
        .font(.subheadline)
    }
}

struct ClothingGuideLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            configuration.icon
            configuration.title
        }
    }
}

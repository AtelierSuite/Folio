import Planner
import SwiftUI

struct ClothingGuideCard: View {
    let guide: ClothingGuide
    let attribution: WeatherAttribution?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            ClothingGuideConditions(guide: guide)
            if hasNotes {
                notes
            }
            if attribution != nil || guide.peakAQI != nil {
                footer
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(14)
        .frame(idealWidth: 280, maxWidth: 300, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ClothingGuideCard")
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: guide.level.symbolName)
                .font(.title2.weight(.medium))
                .foregroundStyle(.tint)
                .frame(width: 42, height: 42)
                .background(.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(guide.level.title)
                    .font(.headline)
                Text(guide.level.advice)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var hasNotes: Bool {
        guide.swingsWidely || guide.needsUmbrella || guide.mask != nil
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 6) {
            if guide.swingsWidely {
                note(
                    String(localized: "Note.Swing", table: "Clothing"),
                    systemImage: "thermometer.variable",
                    color: .orange
                )
            }
            if guide.needsUmbrella {
                note(
                    String(localized: "Note.Umbrella", table: "Clothing"),
                    systemImage: "umbrella.fill",
                    color: .blue
                )
            }
            if let mask = guide.mask {
                note(mask.shortText, systemImage: "facemask.fill", color: mask.tintColor)
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            VStack(alignment: .leading, spacing: 2) {
                if let attribution {
                    WeatherAttributionView(
                        attribution: attribution,
                        alignment: .leading,
                        font: .caption2,
                        verticalPadding: 0
                    )
                }
                if guide.peakAQI != nil {
                    Link(
                        String(localized: "Attribution.AirQuality", table: "Clothing"),
                        destination: OpenMeteoAirQualityProvider.attributionURL
                    )
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func note(_ text: String, systemImage: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: systemImage)
                .foregroundStyle(color)
                .frame(width: 18)
            Text(text)
        }
        .font(.subheadline)
    }
}

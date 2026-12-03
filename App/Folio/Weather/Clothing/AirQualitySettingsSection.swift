import Planner
import SwiftUI

struct AirQualitySettingsSection: View {
    @Environment(WeatherStore.self) private var weather

    var body: some View {
        if weather.providesAirQuality {
            Section {
                Toggle(String(localized: "Settings.ShowAirQuality", table: "Clothing"), isOn: Binding(
                    get: { weather.showsAirQuality },
                    set: { weather.setShowsAirQuality($0) }
                ))
                .accessibilityIdentifier("AirQualityToggle")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(String(localized: "Settings.AirQualityFooter", table: "Clothing"))
                    Link(
                        String(localized: "Attribution.AirQuality", table: "Clothing"),
                        destination: OpenMeteoAirQualityProvider.attributionURL
                    )
                    .font(.footnote)
                    .accessibilityIdentifier("AirQualityAttributionLink")
                }
            }
        }
    }
}

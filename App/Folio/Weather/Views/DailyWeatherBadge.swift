import Planner
import SwiftUI

/// The condition icon and high/low shown on a month day and above each timeline day.
struct DailyWeatherBadge: View {
    let daily: DailyWeather
    static let compactFont = Font.system(size: 9)
    var axis: Axis = .horizontal
    var font = compactFont
    var showsTemperatures = true
    var humidityAlert: HumidityAlert?
    var showsHumidityIcon = false

    var body: some View {
        let layout = axis == .horizontal
            ? AnyLayout(HStackLayout(spacing: 2))
            : AnyLayout(VStackLayout(alignment: .trailing, spacing: 0))
        layout {
            symbol
            if showsTemperatures {
                Text(WeatherFormatting.highLow(daily))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .font(font)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    @ViewBuilder
    private var symbol: some View {
        if let alert = humidityAlert {
            ZStack {
                WeatherSymbolImage(daily.symbolName)
                    .opacity(showsHumidityIcon ? 0 : 1)
                HumidityIcon(alert: alert)
                    .foregroundStyle(alert.tint)
                    .opacity(showsHumidityIcon ? 1 : 0)
            }
        } else {
            WeatherSymbolImage(daily.symbolName)
        }
    }

    private var accessibilityLabel: String {
        let weather = WeatherFormatting.accessibilityLabel(daily)
        guard let alert = humidityAlert else { return weather }
        return "\(weather), \(alert.allDayLabel)"
    }
}

import Planner
import SwiftUI

extension HumidityAlert {
    var tint: Color { self == .high ? .teal : .orange }

    var allDayLabel: String {
        switch self {
        case .high: String(localized: "Humidity.HighAllDay", table: "Weather")
        case .low: String(localized: "Humidity.LowAllDay", table: "Weather")
        }
    }
}

struct HumidityIcon: View {
    let alert: HumidityAlert

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: "humidity.fill")
            Image(systemName: alert == .high ? "arrow.up" : "arrow.down")
                .imageScale(.small)
        }
        .accessibilityElement(children: .ignore)
    }
}

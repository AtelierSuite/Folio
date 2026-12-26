import Planner
import SwiftUI

struct EnergyLevelIcon: View {
    let filledSegments: Int?
    let size: CGFloat

    var body: some View {
        if let filledSegments {
            EnergyBoltGauge(filledSegments: filledSegments, size: size)
        } else {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(.secondary)
        }
    }
}

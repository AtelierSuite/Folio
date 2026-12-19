import SwiftUI

extension View {
    func calendarStripe(_ color: Color?, verticalInset: CGFloat = 0) -> some View {
        padding(.leading, color == nil ? 0 : 16)
            .overlay(alignment: .leading) {
                if let color {
                    Capsule()
                        .fill(color)
                        .frame(width: 5)
                        .padding(.vertical, verticalInset)
                        .accessibilityHidden(true)
                        .allowsHitTesting(false)
                }
            }
    }
}

import SwiftUI

extension View {
    func calendarStripe(_ color: Color, verticalInset: CGFloat = 0) -> some View {
        padding(.leading, 16)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(color)
                    .frame(width: 5)
                    .padding(.vertical, verticalInset)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
    }
}

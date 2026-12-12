import SwiftUI

extension View {
    /// Narrows a single line of text to fit its width, keeping its height, like the month view in Calendar.
    func horizontalTextFit(isEnabled: Bool) -> some View {
        modifier(HorizontalTextFit(isEnabled: isEnabled))
    }
}

private struct HorizontalTextFit: ViewModifier {
    let isEnabled: Bool
    @State private var availableWidth: CGFloat = 0

    private static let minimumHorizontalScale: CGFloat = 0.5

    func body(content: Content) -> some View {
        if isEnabled {
            let containerWidth = availableWidth
            HorizontalTextFitLayout(minimumHorizontalScale: Self.minimumHorizontalScale) {
                content
                    .visualEffect { view, proxy in
                        let displayedWidth = proxy.size.width
                        let scale: CGFloat = containerWidth > 0 && displayedWidth > containerWidth
                            ? containerWidth / displayedWidth
                            : 1
                        return view.scaleEffect(x: scale, y: 1, anchor: .leading)
                    }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
        } else {
            content
        }
    }
}

private struct HorizontalTextFitLayout: Layout {
    let minimumHorizontalScale: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let idealSize = subview.sizeThatFits(.unspecified)
        return CGSize(width: proposal.width ?? idealSize.width, height: idealSize.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        let idealSize = subview.sizeThatFits(.unspecified)
        let displayedWidth = bounds.width > 0 && idealSize.width > bounds.width
            ? min(idealSize.width, bounds.width / minimumHorizontalScale)
            : bounds.width
        subview.place(
            at: bounds.origin,
            anchor: .topLeading,
            proposal: ProposedViewSize(width: displayedWidth, height: bounds.height)
        )
    }
}

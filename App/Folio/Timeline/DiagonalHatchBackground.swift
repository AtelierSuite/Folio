import SwiftUI

struct DiagonalHatchBackground: View {
    let color: Color
    var baseOpacity: Double = 0.08
    var stripeOpacity: Double = 0.11
    var stripeWidth: CGFloat = 3
    var spacing: CGFloat = 9

    var body: some View {
        ZStack {
            Rectangle().fill(color.opacity(baseOpacity))
            Canvas { context, size in
                let step = stripeWidth + spacing
                var offset = -size.height
                while offset < size.width + size.height {
                    var path = Path()
                    path.move(to: CGPoint(x: offset, y: size.height))
                    path.addLine(to: CGPoint(x: offset + size.height, y: 0))
                    context.stroke(
                        path,
                        with: .color(color.opacity(stripeOpacity)),
                        lineWidth: stripeWidth
                    )
                    offset += step
                }
            }
        }
        .allowsHitTesting(false)
    }
}

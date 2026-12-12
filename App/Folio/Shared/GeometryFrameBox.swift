import CoreGraphics

final class GeometryFrameBox {
    var rect: CGRect = .zero

    var center: CGPoint {
        CGPoint(x: rect.midX, y: rect.midY)
    }
}

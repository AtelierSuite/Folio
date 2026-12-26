import Planner
import SwiftUI

struct EnergyBleedView: View {
    let context: TimelineLayerContext

    var body: some View {
        let now = Date.now
        if let today = context.days.intervals.firstIndex(where: { $0.contains(now) }) {
            let curve = EnergyPreview.todaysCurve(calendar: context.days.calendar)
            GeometryReader { proxy in
                let columnWidth = proxy.size.width / CGFloat(max(context.days.count, 1))
                EnergyDayBleedView(curve: curve, hourHeight: context.hourHeight)
                    .frame(width: columnWidth, height: proxy.size.height)
                    .visualEffect { content, proxy in
                        content.opacity(Self.onScreenFraction(of: proxy))
                    }
                    .offset(x: CGFloat(today) * columnWidth)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private nonisolated static func onScreenFraction(of proxy: GeometryProxy) -> Double {
        guard let viewport = proxy.bounds(of: .scrollView(axis: .horizontal)), proxy.size.width > 0 else {
            return 1
        }
        let visible = min(proxy.size.width, viewport.maxX) - max(0, viewport.minX)
        return Double(min(max(visible / proxy.size.width, 0), 1))
    }
}

private struct EnergyDayBleedView: View {
    let curve: EnergyCurve
    let hourHeight: CGFloat

    var body: some View {
        Canvas { graphics, size in
            let reach = min(48, size.width * 0.3)
            let bounds = CGRect(origin: .zero, size: size)
            graphics.drawTinted(with: EnergyGlowStyle.peakShading(curve, hourHeight: hourHeight), in: bounds) { layer in
                layer.drawSoftened { fraction in
                    outline(reach: reach * fraction, strength: curve.peakStrength(atHour:))
                } draw: { copy, area in
                    copy.fill(area, with: .color(.white))
                }
            }
            graphics.drawTinted(with: EnergyGlowStyle.lowShading(curve, hourHeight: hourHeight), in: bounds) { layer in
                layer.drawSoftened { fraction in
                    outline(reach: reach * 0.65 * fraction, strength: curve.lowStrength(atHour:))
                } draw: { copy, area in
                    copy.drawEnergyStripes(in: area, color: .white, opacity: 1)
                }
            }
        }
    }

    private func outline(reach: CGFloat, strength: (Double) -> Double) -> Path {
        EnergyGlowStyle.outline(edgeX: 0, reach: reach, direction: 1, hourHeight: hourHeight, strength: strength)
    }
}

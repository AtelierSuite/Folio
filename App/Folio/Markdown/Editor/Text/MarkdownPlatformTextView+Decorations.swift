#if canImport(UIKit)
import UIKit

typealias MarkdownPlatformTextView = MarkdownUITextView
#else
import AppKit

typealias MarkdownPlatformTextView = MarkdownNSTextView
#endif

extension MarkdownPlatformTextView {
    func layoutListDecorations(force: Bool = false) {
        guard let textLayoutManager, !listDecorations.isEmpty else {
            if !decorationViews.isEmpty {
                decorationViews.forEach { $0.removeFromSuperview() }
                decorationViews = []
                displayedDecorations = []
            }
            return
        }
        guard let viewportRange = textLayoutManager.textViewportLayoutController.viewportRange,
              let characterRange = textLayoutManager.viewportCharacterRange() else {
            return
        }
        let visibleDecorations = listDecorations.filter {
            NSIntersectionRange($0.range, characterRange).length > 0
        }
        guard force || visibleDecorations != displayedDecorations else { return }
        textLayoutManager.ensureLayout(for: viewportRange)
        let origin = decorationOrigin
        let lineWidth = decorationLineWidth
        let anchorLocation = viewportRange.location
        let anchorOffset = characterRange.location

        if visibleDecorations == displayedDecorations, decorationViews.count == visibleDecorations.count {
            for (index, decoration) in visibleDecorations.enumerated() {
                guard let lineFrame = textLayoutManager.frame(
                    ofCharacterRange: decoration.range,
                    relativeTo: anchorLocation,
                    atOffset: anchorOffset
                ) else { continue }
                decorationViews[index].frame = decoration.frame(inLine: lineFrame, origin: origin, lineWidth: lineWidth)
            }
            return
        }

        displayedDecorations = visibleDecorations
        decorationViews.forEach { $0.removeFromSuperview() }
        decorationViews = visibleDecorations.compactMap { decoration in
            guard let lineFrame = textLayoutManager.frame(
                ofCharacterRange: decoration.range,
                relativeTo: anchorLocation,
                atOffset: anchorOffset
            ) else { return nil }
            let view = decorationView(for: decoration)
            view.frame = decoration.frame(inLine: lineFrame, origin: origin, lineWidth: lineWidth)
            addSubview(view)
            return view
        }
    }
}

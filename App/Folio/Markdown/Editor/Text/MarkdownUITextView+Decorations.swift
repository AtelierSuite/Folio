#if os(iOS)
import UIKit

extension MarkdownUITextView {
    private struct SymbolKey: Hashable {
        let name: String
        let pointSize: CGFloat
    }

    private static var symbolCache: [SymbolKey: UIImage] = [:]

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
        let origin = CGPoint(x: textContainerInset.left, y: textContainerInset.top)
        let lineWidth = bounds.width - (textContainerInset.left + textContainerInset.right)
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

    private func decorationView(for decoration: MarkdownListDecoration) -> UIView {
        if decoration.kind == .rule {
            let line = UIView()
            line.backgroundColor = MarkdownEditorStyle.separatorColor
            return line
        }
        let image = Self.cachedSymbol(named: decoration.symbolName, pointSize: MarkdownEditorStyle.bodyFont.pointSize)
        guard case .task = decoration.kind else {
            let imageView = UIImageView(image: image)
            imageView.tintColor = decoration.tintColor
            imageView.contentMode = .scaleAspectFit
            return imageView
        }
        let button = UIButton(primaryAction: UIAction { [weak self] _ in
            self?.onToggleTask?(decoration.range)
        })
        button.setImage(image, for: .normal)
        button.tintColor = decoration.tintColor
        button.accessibilityLabel = decoration.accessibilityLabel
        return button
    }

    private static func cachedSymbol(named name: String, pointSize: CGFloat) -> UIImage? {
        let key = SymbolKey(name: name, pointSize: pointSize)
        if let cached = symbolCache[key] {
            return cached
        }
        let configuration = UIImage.SymbolConfiguration(pointSize: pointSize)
        guard let image = UIImage(systemName: name, withConfiguration: configuration) else { return nil }
        symbolCache[key] = image
        return image
    }
}
#endif

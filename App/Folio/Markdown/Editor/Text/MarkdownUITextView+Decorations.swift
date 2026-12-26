#if os(iOS)
import UIKit

extension MarkdownUITextView {
    private struct SymbolKey: Hashable {
        let name: String
        let pointSize: CGFloat
    }

    private static var symbolCache: [SymbolKey: UIImage] = [:]

    var decorationOrigin: CGPoint { CGPoint(x: textContainerInset.left, y: textContainerInset.top) }
    var decorationLineWidth: CGFloat { bounds.width - textContainerInset.left - textContainerInset.right }

    func decorationView(for decoration: MarkdownListDecoration) -> UIView {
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

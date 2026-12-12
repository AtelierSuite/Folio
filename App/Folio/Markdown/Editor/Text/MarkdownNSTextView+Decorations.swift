#if os(macOS)
import AppKit

extension MarkdownNSTextView {
    private struct SymbolKey: Hashable {
        let name: String
        let pointSize: CGFloat
    }

    private static var symbolCache: [SymbolKey: NSImage] = [:]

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
        let origin = textContainerOrigin
        let lineWidth = bounds.width - (textContainerInset.width * 2)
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

    private func decorationView(for decoration: MarkdownListDecoration) -> NSView {
        if decoration.kind == .rule {
            let line = NSView()
            line.wantsLayer = true
            line.layer?.backgroundColor = MarkdownEditorStyle.separatorColor.cgColor
            return line
        }
        let image = Self.cachedSymbol(
            named: decoration.symbolName,
            pointSize: MarkdownEditorStyle.bodyFont.pointSize,
            accessibilityDescription: decoration.accessibilityLabel
        )
        guard case .task = decoration.kind else {
            let imageView = NSImageView()
            imageView.image = image
            imageView.contentTintColor = decoration.tintColor
            imageView.imageScaling = .scaleProportionallyUpOrDown
            return imageView
        }
        let button = MarkdownTaskButton(range: decoration.range) { [weak self] range in
            self?.onToggleTask?(range)
        }
        button.image = image
        button.contentTintColor = decoration.tintColor
        button.setAccessibilityLabel(decoration.accessibilityLabel)
        return button
    }

    private static func cachedSymbol(
        named name: String,
        pointSize: CGFloat,
        accessibilityDescription: String?
    ) -> NSImage? {
        let key = SymbolKey(name: name, pointSize: pointSize)
        if let cached = symbolCache[key] {
            return cached
        }
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)
        guard let image = NSImage(
            systemSymbolName: name,
            accessibilityDescription: accessibilityDescription
        )?.withSymbolConfiguration(configuration) else {
            return nil
        }
        symbolCache[key] = image
        return image
    }
}

final class MarkdownTaskButton: NSButton {
    private let range: NSRange
    private let onToggle: (NSRange) -> Void

    init(range: NSRange, onToggle: @escaping (NSRange) -> Void) {
        self.range = range
        self.onToggle = onToggle
        super.init(frame: .zero)
        isBordered = false
        imageScaling = .scaleProportionallyUpOrDown
        title = ""
        target = self
        action = #selector(toggle)
    }

    required init?(coder: NSCoder) {
        nil
    }

    @objc private func toggle() {
        onToggle(range)
    }
}
#endif

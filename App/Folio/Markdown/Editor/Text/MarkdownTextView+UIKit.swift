#if os(iOS)
import Planner
import SwiftUI
import UIKit

extension MarkdownTextView: UIViewRepresentable {
    func makeUIView(context: Context) -> MarkdownUITextView {
        let textView = MarkdownUITextView(frame: .zero, textContainer: nil)
        textView.delegate = context.coordinator
        textView.backgroundColor = .clear
        textView.allowsEditingTextAttributes = false
        textView.adjustsFontForContentSizeCategory = true
        textView.smartQuotesType = .no
        textView.smartDashesType = .no
        textView.alwaysBounceVertical = true
        textView.keyboardDismissMode = .interactive
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 24, right: 12)
        textView.typingAttributes = MarkdownTextStyler.baseAttributes
        textView.onToggleTask = { [weak coordinator = context.coordinator] range in
            coordinator?.toggleTask(markerRange: range)
        }
        textView.onPasteMarkdown = { [weak coordinator = context.coordinator] markdown in
            coordinator?.pasteImages(inMarkdown: markdown) ?? false
        }
        textView.onImageWidthChange = { [weak coordinator = context.coordinator] in
            coordinator?.loadImages()
        }
        context.coordinator.attach(textView)
        if focusesOnAppear {
            Task { @MainActor in
                textView.becomeFirstResponder()
            }
        }
        return textView
    }

    func updateUIView(_ textView: MarkdownUITextView, context: Context) {
        context.coordinator.update(text: $text, baseURL: baseURL)
        textView.onPasteImage = onPasteImage
        if textView.contentInset.bottom != bottomInset {
            textView.contentInset.bottom = bottomInset
            textView.verticalScrollIndicatorInsets.bottom = bottomInset
        }
    }
}

final class MarkdownUITextView: UITextView, MarkdownTextHost {
    private let textUndoManager = UndoManager()
    var onToggleTask: ((NSRange) -> Void)?
    var onPasteImage: ((MarkdownPastedImage) -> Void)?
    var onPasteMarkdown: ((String) -> Bool)?
    var onImageWidthChange: (() -> Void)?
    var listDecorations: [MarkdownListDecoration] = []
    var displayedDecorations: [MarkdownListDecoration] = []
    var decorationViews: [UIView] = []
    private var decoratedSize = CGSize.zero

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = CGSize(width: bounds.width, height: contentSize.height)
        if size != decoratedSize {
            if size.width != decoratedSize.width {
                onImageWidthChange?()
            }
            decoratedSize = size
            layoutListDecorations(force: true)
        } else {
            layoutListDecorations()
        }
    }

    /// Text views that don't edit text attributes only paste text, so an image on the pasteboard is taken here.
    override func paste(_ sender: Any?) {
        if let onPasteImage, let image = MarkdownPastedImage.fromPasteboard() {
            onPasteImage(image)
        } else if let markdown = UIPasteboard.general.string, onPasteMarkdown?(markdown) == true {
            return
        } else {
            super.paste(sender)
        }
    }

    override func copy(_ sender: Any?) {
        let markdown = MarkdownAttributedText.markdownWithImages(from: textStorage, selection: selectedRange)
        super.copy(sender)
        if let markdown {
            UIPasteboard.general.string = markdown
        }
    }

    override func cut(_ sender: Any?) {
        let markdown = MarkdownAttributedText.markdownWithImages(from: textStorage, selection: selectedRange)
        super.cut(sender)
        if let markdown {
            UIPasteboard.general.string = markdown
        }
    }

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(paste(_:)), onPasteImage != nil, MarkdownPastedImage.isAvailable {
            return true
        }
        return super.canPerformAction(action, withSender: sender)
    }

    func showListDecorations(_ decorations: [MarkdownListDecoration]) {
        listDecorations = decorations
        layoutListDecorations(force: true)
    }

    func relayoutListDecorations() {
        layoutListDecorations(force: true)
    }

    override var undoManager: UndoManager? {
        textUndoManager
    }

    var markdownStorage: NSTextStorage {
        textStorage
    }

    var markdownSelection: NSRange {
        get { selectedRange }
        set { selectedRange = newValue }
    }

    var isConvertingText: Bool {
        markedTextRange != nil
    }

    var markdownUndoManager: UndoManager {
        textUndoManager
    }

    var markdownImagePixelWidth: Int {
        guard bounds.width > 0 else { return 0 }
        let width = textContainer.size.width - textContainer.lineFragmentPadding * 2
        return MarkdownThumbnailSize.pixelWidth(forPointWidth: width, scale: traitCollection.displayScale)
    }

    func prepareForProgrammaticEdit() {}

    func focusMarkdownText() {
        becomeFirstResponder()
    }
}

extension MarkdownTextCoordinator: UITextViewDelegate {
    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        if text == "\n", textView.markedTextRange == nil, continueList() {
            return false
        }
        if textView.markedTextRange == nil {
            recordEdit(range: range, replacementLength: (text as NSString).length)
        }
        return true
    }

    func textViewDidChange(_ textView: UITextView) {
        guard textView.markedTextRange == nil else { return }
        textDidChange()
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        guard textView.markedTextRange == nil else { return }
        selectionDidChange()
        if textView.typingAttributes[.attachment] != nil || Self.isHidden(textView.typingAttributes) {
            textView.typingAttributes = MarkdownTextStyler.baseAttributes
        }
    }

    func textViewDidBeginEditing(_ textView: UITextView) {
        setEditing(true)
    }

    func textViewDidEndEditing(_ textView: UITextView) {
        setEditing(false)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        (scrollView as? MarkdownUITextView)?.layoutListDecorations()
    }
}
#endif

#if os(macOS)
import AppKit
import Planner
import SwiftUI

extension MarkdownTextView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSScrollView {
        let textView = MarkdownNSTextView(usingTextLayoutManager: true)
        textView.delegate = context.coordinator
        textView.drawsBackground = false
        textView.isRichText = true
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.textContainerInset = NSSize(width: 12, height: 16)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.typingAttributes = MarkdownTextStyler.baseAttributes
        textView.onFocusChange = { [weak coordinator = context.coordinator] isFocused in
            coordinator?.setEditing(isFocused)
        }
        textView.onToggleTask = { [weak coordinator = context.coordinator] range in
            coordinator?.toggleTask(markerRange: range)
        }
        textView.onPasteMarkdown = { [weak coordinator = context.coordinator] markdown in
            coordinator?.pasteImages(inMarkdown: markdown) ?? false
        }
        textView.onImageWidthChange = { [weak coordinator = context.coordinator] in
            coordinator?.loadImages()
        }
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.documentView = textView
        scrollView.contentView.postsBoundsChangedNotifications = true
        textView.observeScrollBounds(of: scrollView.contentView)
        context.coordinator.attach(textView)
        if focusesOnAppear {
            Task { @MainActor in
                textView.focusMarkdownText()
            }
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.update(text: $text, baseURL: baseURL)
        (scrollView.documentView as? MarkdownNSTextView)?.onPasteImage = onPasteImage
        if scrollView.contentInsets.bottom != bottomInset {
            scrollView.contentInsets.bottom = bottomInset
        }
    }
}

final class MarkdownNSTextView: NSTextView, MarkdownTextHost {
    var onFocusChange: ((Bool) -> Void)?
    var onToggleTask: ((NSRange) -> Void)?
    var onPasteImage: ((MarkdownPastedImage) -> Void)?
    var onPasteMarkdown: ((String) -> Bool)?
    var onImageWidthChange: (() -> Void)?
    var listDecorations: [MarkdownListDecoration] = []
    var displayedDecorations: [MarkdownListDecoration] = []
    var decorationViews: [NSView] = []
    private let textUndoManager = UndoManager()
    private var scrollObserver: NSObjectProtocol?

    func observeScrollBounds(of clipView: NSClipView) {
        if let scrollObserver {
            NotificationCenter.default.removeObserver(scrollObserver)
        }
        scrollObserver = NotificationCenter.default.addObserver(
            forName: NSView.boundsDidChangeNotification,
            object: clipView,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.layoutListDecorations()
            }
        }
    }

    isolated deinit {
        if let scrollObserver {
            NotificationCenter.default.removeObserver(scrollObserver)
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        let sizeChanged = newSize != frame.size
        let widthChanged = newSize.width != frame.width
        super.setFrameSize(newSize)
        if sizeChanged {
            layoutListDecorations(force: true)
        }
        if widthChanged {
            onImageWidthChange?()
        }
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        onImageWidthChange?()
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

    override func becomeFirstResponder() -> Bool {
        let didBecome = super.becomeFirstResponder()
        if didBecome {
            onFocusChange?(true)
        }
        return didBecome
    }

    override func resignFirstResponder() -> Bool {
        let didResign = super.resignFirstResponder()
        if didResign {
            onFocusChange?(false)
        }
        return didResign
    }

    /// The window's undo manager also holds the app's undo steps, so the text keeps its own and the
    /// Edit menu's Undo and Redo, which go to the window by default, are taken here first.
    @objc func undo(_ sender: Any?) {
        textUndoManager.undo()
    }

    @objc func redo(_ sender: Any?) {
        textUndoManager.redo()
    }

    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        switch item.action {
        case #selector(undo(_:)): textUndoManager.canUndo
        case #selector(redo(_:)): textUndoManager.canRedo
        case #selector(paste(_:)) where onPasteImage != nil && MarkdownPastedImage.isAvailable: true
        default: super.validateUserInterfaceItem(item)
        }
    }

    override func paste(_ sender: Any?) {
        if let onPasteImage, let image = MarkdownPastedImage.fromPasteboard() {
            onPasteImage(image)
        } else if let markdown = NSPasteboard.general.string(forType: .string), onPasteMarkdown?(markdown) == true {
            return
        } else {
            pasteAsPlainText(sender)
        }
    }

    override func writeSelection(to pasteboard: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool {
        guard let markdown = MarkdownAttributedText.markdownWithImages(
            from: markdownStorage,
            selection: selectedRange()
        ) else {
            return super.writeSelection(to: pasteboard, types: types)
        }
        pasteboard.clearContents()
        return pasteboard.setString(markdown, forType: .string)
    }

    var markdownStorage: NSTextStorage {
        textStorage ?? NSTextStorage()
    }

    var markdownSelection: NSRange {
        get { selectedRange() }
        set { setSelectedRange(newValue) }
    }

    var isConvertingText: Bool {
        hasMarkedText()
    }

    var markdownUndoManager: UndoManager {
        textUndoManager
    }

    var markdownImagePixelWidth: Int {
        guard frame.width > 0, let textContainer else { return 0 }
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let width = textContainer.size.width - textContainer.lineFragmentPadding * 2
        return MarkdownThumbnailSize.pixelWidth(forPointWidth: width, scale: scale)
    }

    func prepareForProgrammaticEdit() {
        breakUndoCoalescing()
    }

    func focusMarkdownText() {
        window?.makeFirstResponder(self)
    }
}

extension MarkdownTextCoordinator: NSTextViewDelegate {
    func textView(
        _ textView: NSTextView,
        shouldChangeTextIn affectedCharRange: NSRange,
        replacementString: String?
    ) -> Bool {
        if let replacementString, !textView.hasMarkedText() {
            recordEdit(range: affectedCharRange, replacementLength: (replacementString as NSString).length)
        }
        return true
    }

    func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        guard commandSelector == #selector(NSResponder.insertNewline(_:)), !textView.hasMarkedText() else {
            return false
        }
        return continueList()
    }

    func textDidChange(_ notification: Notification) {
        guard let textView = notification.object as? NSTextView, !textView.hasMarkedText() else { return }
        textDidChange()
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        guard let textView = notification.object as? NSTextView, !textView.hasMarkedText() else { return }
        selectionDidChange()
        if textView.typingAttributes[.attachment] != nil || Self.isHidden(textView.typingAttributes) {
            textView.typingAttributes = MarkdownTextStyler.baseAttributes
        }
    }
}
#endif

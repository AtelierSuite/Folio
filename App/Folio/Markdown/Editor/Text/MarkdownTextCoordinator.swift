import Planner
import SwiftUI

final class MarkdownTextCoordinator: NSObject {
    private var text: Binding<String>
    private(set) var baseURL: URL?
    let controller: MarkdownEditorController
    weak var host: MarkdownTextHost?
    private var lastMarkdown: String?
    var revealedLines: NSRange?
    var cachedHighlights: [MarkdownHighlight]?
    var lastStyledLength = 0
    var lastExpandedRevealed: NSRange?
    var pendingEdit: PendingEdit?
    private var publishTask: Task<Void, Never>?
    var imageLoads: [ObjectIdentifier: Task<Void, Never>] = [:]

    struct PendingEdit {
        let range: NSRange
        let replacementLength: Int
    }

    init(text: Binding<String>, baseURL: URL?, controller: MarkdownEditorController) {
        self.text = text
        self.baseURL = baseURL
        self.controller = controller
    }

    func attach(_ host: MarkdownTextHost) {
        self.host = host
        controller.coordinator = self
        load(text.wrappedValue)
    }

    func update(text: Binding<String>, baseURL: URL?) {
        self.text = text
        let hasMoved = baseURL?.standardizedFileURL != self.baseURL?.standardizedFileURL
        self.baseURL = baseURL
        // Loading would drop what is still being typed.
        guard text.wrappedValue != lastMarkdown || (hasMoved && !hasPendingInput) else { return }
        load(text.wrappedValue)
    }

    func textDidChange() {
        guard host != nil else { return }
        restyleAfterEdit()
        schedulePublish()
    }

    /// Whether text on screen hasn't reached the binding yet, including text still being converted.
    var hasPendingInput: Bool {
        publishTask != nil || host?.isConvertingText == true
    }

    func recordEdit(range: NSRange, replacementLength: Int) {
        pendingEdit = PendingEdit(range: range, replacementLength: replacementLength)
    }

    /// Restyling while the text view is still placing the caret for the tap that began editing moves the
    /// caret to the end, so the symbols on the tapped line are revealed once that tap is handled.
    func setEditing(_ isEditing: Bool) {
        controller.isEditing = isEditing
        if !isEditing, publishTask != nil {
            publish()
        }
        Task { @MainActor [weak self] in
            self?.restyleSelection()
        }
    }

    func selectionDidChange() {
        guard currentRevealedLines() != revealedLines else { return }
        restyleSelection()
    }

    func restyle() {
        guard let host else { return }
        pendingEdit = nil
        revealedLines = currentRevealedLines()
        let selection = host.markdownSelection
        let storage = host.markdownStorage
        let highlights = MarkdownHighlighter.highlights(in: storage.string)
        let revealedSelection = controller.isEditing ? selection : nil
        let string = storage.string as NSString
        let fullRange = NSRange(location: 0, length: storage.length)
        let decorations = MarkdownTextStyler.style(
            storage,
            in: [fullRange],
            highlights: highlights,
            revealing: revealedSelection
        )
        cachedHighlights = highlights
        lastStyledLength = storage.length
        lastExpandedRevealed = revealedSelection.map {
            MarkdownTextStyler.expanded($0, toBlocksIn: highlights, of: string)
        }
        if host.markdownSelection != selection {
            host.markdownSelection = selection
        }
        host.showListDecorations(decorations)
    }

    func currentRevealedLines() -> NSRange? {
        guard let host, controller.isEditing else { return nil }
        let string = host.markdownStorage.string as NSString
        return string.paragraphRange(for: Self.clamped(host.markdownSelection, to: string.length))
    }

    private func load(_ markdown: String) {
        guard let host else { return }
        publishTask?.cancel()
        publishTask = nil
        let selection = host.markdownSelection
        let storage = host.markdownStorage
        let loaded = attributedString(fromMarkdown: markdown)
        cancelImageLoads()
        storage.setAttributedString(loaded)
        lastMarkdown = markdown
        host.markdownUndoManager.removeAllActions()
        host.markdownSelection = Self.clamped(selection, to: storage.length)
        restyle()
        host.typingAttributes = MarkdownTextStyler.baseAttributes
        loadImages()
    }

    private func schedulePublish() {
        publishTask?.cancel()
        publishTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            self?.publish()
        }
    }

    func publish() {
        publishTask?.cancel()
        publishTask = nil
        guard let host else { return }
        let markdown = MarkdownAttributedText.markdown(from: host.markdownStorage)
        lastMarkdown = markdown
        if text.wrappedValue != markdown {
            text.wrappedValue = markdown
        }
    }

    isolated deinit {
        publishTask?.cancel()
        cancelImageLoads()
    }

    static func isHidden(_ attributes: [NSAttributedString.Key: Any]) -> Bool {
        (attributes[.font] as? PlatformFont).map { $0.pointSize < 1 } ?? false
    }

    static func clamped(_ range: NSRange, to length: Int) -> NSRange {
        let location = min(range.location, length)
        return NSRange(location: location, length: min(range.length, length - location))
    }
}

import Foundation
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

protocol MarkdownTextHost: AnyObject {
    var markdownStorage: NSTextStorage { get }
    var markdownSelection: NSRange { get set }
    var markdownUndoManager: UndoManager { get }
    var typingAttributes: [NSAttributedString.Key: Any] { get set }
    var markdownImagePixelWidth: Int { get }
    var isConvertingText: Bool { get }
    func prepareForProgrammaticEdit()
    func focusMarkdownText()
    func showListDecorations(_ decorations: [MarkdownListDecoration])
    func relayoutListDecorations()
}

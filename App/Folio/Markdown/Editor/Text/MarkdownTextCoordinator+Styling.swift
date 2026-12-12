import Foundation
import Planner
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

extension MarkdownTextCoordinator {
    func restyleSelection() {
        guard let host, let highlights = cachedHighlights, host.markdownStorage.length == lastStyledLength else {
            restyle()
            return
        }
        revealedLines = currentRevealedLines()
        let selection = host.markdownSelection
        let storage = host.markdownStorage
        let string = storage.string as NSString
        let revealedSelection = controller.isEditing ? selection : nil
        let newExpanded = revealedSelection.map {
            MarkdownTextStyler.expanded($0, toBlocksIn: highlights, of: string)
        }
        var dirtyRanges: [NSRange] = []
        if let previous = lastExpandedRevealed {
            dirtyRanges.append(previous)
        }
        if let newExpanded {
            dirtyRanges.append(newExpanded)
        }
        let decorations = MarkdownTextStyler.style(
            storage,
            in: dirtyRanges,
            highlights: highlights,
            revealing: revealedSelection
        )
        lastExpandedRevealed = newExpanded
        if host.markdownSelection != selection {
            host.markdownSelection = selection
        }
        host.showListDecorations(decorations)
    }

    func restyleAfterEdit() {
        guard let host else { return }
        let edit = pendingEdit
        pendingEdit = nil
        let storage = host.markdownStorage
        let delta = storage.length - lastStyledLength
        guard let edit,
              let previousHighlights = cachedHighlights,
              delta == edit.replacementLength - edit.range.length,
              let ranges = incrementalParagraphRanges(
                for: edit,
                in: storage.string as NSString,
                delta: delta,
                previousHighlights: previousHighlights
              ) else {
            restyle()
            return
        }

        let updatedLineHighlights = MarkdownHighlighter.highlights(in: storage.string, lineRange: ranges.newRange)
        let updatedHighlights = Self.spliceHighlights(
            previousHighlights,
            replacing: ranges.oldRange,
            with: updatedLineHighlights,
            delta: delta
        )
        applyIncrementalStyle(
            in: storage,
            host: host,
            ranges: ranges,
            delta: delta,
            highlights: updatedHighlights
        )
    }

    private func incrementalParagraphRanges(
        for edit: PendingEdit,
        in string: NSString,
        delta: Int,
        previousHighlights: [MarkdownHighlight]
    ) -> (oldRange: NSRange, newRange: NSRange)? {
        let insertedRange = Self.clamped(
            NSRange(location: edit.range.location, length: edit.replacementLength),
            to: string.length
        )
        let newRange = string.paragraphRange(for: insertedRange)
        let oldLength = newRange.length - delta
        guard oldLength >= 0, newRange.location + oldLength <= lastStyledLength else { return nil }
        let oldRange = NSRange(location: newRange.location, length: oldLength)
        let touchesBlock = previousHighlights.contains { highlight in
            (highlight.kind == .frontMatter || highlight.kind == .codeBlock)
                && (NSIntersectionRange(highlight.range, oldRange).length > 0
                    || oldRange.location == 0 && highlight.kind == .frontMatter)
        }
        guard !touchesBlock, !MarkdownHighlighter.containsBlockDelimiter(string.substring(with: newRange)) else {
            return nil
        }
        return (oldRange, newRange)
    }

    private func applyIncrementalStyle(
        in storage: NSTextStorage,
        host: MarkdownTextHost,
        ranges: (oldRange: NSRange, newRange: NSRange),
        delta: Int,
        highlights: [MarkdownHighlight]
    ) {
        let string = storage.string as NSString
        revealedLines = currentRevealedLines()
        let selection = host.markdownSelection
        let revealedSelection = controller.isEditing ? selection : nil
        let newExpanded = revealedSelection.map {
            MarkdownTextStyler.expanded($0, toBlocksIn: highlights, of: string)
        }
        var dirtyRanges = [ranges.newRange]
        if let previous = lastExpandedRevealed {
            let shiftedPrevious = Self.shiftRange(previous, after: ranges.oldRange, by: delta)
            dirtyRanges.append(Self.clamped(shiftedPrevious, to: storage.length))
        }
        if let newExpanded {
            dirtyRanges.append(newExpanded)
        }

        let decorations = MarkdownTextStyler.style(
            storage,
            in: dirtyRanges,
            highlights: highlights,
            revealing: revealedSelection
        )
        cachedHighlights = highlights
        lastStyledLength = storage.length
        lastExpandedRevealed = newExpanded
        if host.markdownSelection != selection {
            host.markdownSelection = selection
        }
        host.showListDecorations(decorations)
    }

    private static func spliceHighlights(
        _ highlights: [MarkdownHighlight],
        replacing oldRange: NSRange,
        with replacements: [MarkdownHighlight],
        delta: Int
    ) -> [MarkdownHighlight] {
        let oldEnd = NSMaxRange(oldRange)
        var result: [MarkdownHighlight] = []
        result.reserveCapacity(highlights.count + replacements.count)
        var insertedReplacements = false

        for highlight in highlights {
            let highlightEnd = NSMaxRange(highlight.range)
            if highlightEnd <= oldRange.location {
                result.append(highlight)
            } else if highlight.range.location >= oldEnd {
                if !insertedReplacements {
                    result.append(contentsOf: replacements)
                    insertedReplacements = true
                }
                let shifted = NSRange(location: highlight.range.location + delta, length: highlight.range.length)
                result.append(MarkdownHighlight(highlight.kind, shifted))
            }
        }
        if !insertedReplacements {
            result.append(contentsOf: replacements)
        }
        return result
    }

    private static func shiftRange(_ range: NSRange, after oldRange: NSRange, by delta: Int) -> NSRange {
        let oldEnd = NSMaxRange(oldRange)
        if NSMaxRange(range) <= oldRange.location {
            return range
        }
        if range.location >= oldEnd {
            return NSRange(location: max(0, range.location + delta), length: range.length)
        }
        return NSRange(location: range.location, length: max(0, range.length + delta))
    }
}

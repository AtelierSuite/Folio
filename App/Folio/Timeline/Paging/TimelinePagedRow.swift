import SwiftUI

/// A row above the grid that shows the pages the grid shows, in the same place. It isn't a
/// scroll view itself: it follows the scroll offset the grid reports.
struct TimelinePagedRow<Content: View>: View {
    let frames: TimelinePageFrames
    let pages: TimelinePages
    let scrolledPage: Date?
    @ViewBuilder let content: (Date) -> Content

    var body: some View {
        let pageWidth = pages.pageWidth(viewportWidth: frames.viewportWidth)
        let shown = pages.shownPages(frames: frames, scrolledPage: scrolledPage)
        HStack(alignment: .top, spacing: 0) {
            ForEach(shown.pages, id: \.self) { page in
                content(page)
                    .frame(width: pageWidth)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .modifier(TimelinePagedRowOffset(frames: frames, followsScroll: shown.followsScroll))
        // Without minWidth the frame grows to the row's full width while two pages show, and gets centered.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
        .clipped()
    }
}

/// The pages the grid shows as one undivided span, for content that runs across page edges.
struct TimelinePagedSpan<Content: View>: View {
    let frames: TimelinePageFrames
    let pages: TimelinePages
    let scrolledPage: Date?
    @ViewBuilder let content: (Range<Int>) -> Content

    var body: some View {
        let shown = pages.shownPages(frames: frames, scrolledPage: scrolledPage)
        content(pages.dayRange(of: shown.pages))
            .frame(width: pages.pageWidth(viewportWidth: frames.viewportWidth) * CGFloat(shown.pages.count))
            .modifier(TimelinePagedRowOffset(frames: frames, followsScroll: shown.followsScroll))
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
            .clipped()
    }
}

extension TimelinePages {
    /// Until the grid reports where it is, or while it reports pages from before a rebuild, the
    /// pages are drawn from the scrolled page onwards, which is where a freshly built grid sits.
    @MainActor
    func shownPages(
        frames: TimelinePageFrames, scrolledPage: Date?
    ) -> (pages: ArraySlice<Date>, followsScroll: Bool) {
        if let shown = frames.shownPages, let first = index(of: shown.firstPage) {
            return (starts[first..<min(first + shown.count, starts.count)], true)
        }
        let pageWidth = pageWidth(viewportWidth: frames.viewportWidth)
        guard pageWidth > 0, let scrolledPage, let first = index(of: scrolledPage) else { return ([], false) }
        let count = Int((frames.viewportWidth / pageWidth).rounded(.up))
        return (starts[first..<min(first + count, starts.count)], false)
    }

    func dayRange(of shownPages: ArraySlice<Date>) -> Range<Int> {
        (shownPages.startIndex * daysPerPage)..<(shownPages.endIndex * daysPerPage)
    }
}

/// Reads the offset on its own, so scrolling moves the row without building its pages again.
private struct TimelinePagedRowOffset: ViewModifier {
    let frames: TimelinePageFrames
    let followsScroll: Bool

    func body(content: Content) -> some View {
        content.offset(x: followsScroll ? frames.leadingOffset : 0)
    }
}

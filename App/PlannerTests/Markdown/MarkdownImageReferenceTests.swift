@testable import Planner
import Foundation
import Testing
import UniformTypeIdentifiers

struct MarkdownImageReferenceTests {
    @Test(arguments: [
        ("![photo (1)](assets/photo%20(1).png)", "photo (1)", "assets/photo%20(1).png"),
        ("![photo (1)](assets/photo%20%281%29.png)", "photo (1)", "assets/photo%20%281%29.png"),
        ("![plan [2]](assets/plan%20%5B2%5D.png)", "plan [2]", "assets/plan%20%5B2%5D.png"),
        ("![smile](assets/a(b.png)", "smile", "assets/a(b.png"),
        ("![photo](assets/photo.png \"Title\")", "photo", "assets/photo.png")
    ])
    func readsTheAltTextAndSource(text: String, altText: String, source: String) throws {
        let reference = try #require(MarkdownImageReference.references(in: text).first)
        #expect(reference.altText == altText)
        #expect(reference.source == source)
        #expect(reference.range.length == (text as NSString).length)
    }

    @Test func separatesImagesOnOneLine() {
        let references = MarkdownImageReference.references(in: "![a](a(1).png) and (![b [2]](b.png))")
        #expect(references.map(\.source) == ["a(1).png", "b.png"])
    }

    @Test(arguments: ["photo (1).png", "plan [2].png", "a) b(.png", "100% [done] (x).png"])
    func attachedImagesCanBeReadBack(fileName: String) throws {
        let attachment = NoteAttachment(data: Data(), fileName: fileName, type: .png)
        let markdown = attachment.markdownLink(to: "assets/\(fileName)")
        let reference = try #require(MarkdownImageReference.references(in: markdown).first)
        #expect(reference.source.removingPercentEncoding == "assets/\(fileName)")
        #expect(MarkdownFileNames.names(in: markdown).contains(fileName))
    }
}

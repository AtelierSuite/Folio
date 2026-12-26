@testable import Planner
import Testing

struct MarkdownFileNamesTests {
    @Test(arguments: [
        ("![photo (1)](assets/photo%20(1).png)", "photo (1).png"),
        ("![photo (1)](assets/photo%20%281%29.png)", "photo (1).png"),
        ("![photo (1)](<assets/photo (1).png>)", "photo (1).png"),
        ("![photo (1)](assets/photo (1).png)", "photo (1).png"),
        ("![](assets/photo%20(1).png \"Holiday (May)\")", "photo (1).png"),
        ("See [report (final)](assets/report%20(final).pdf) (new).", "report (final).pdf"),
        ("![plan [2]](assets/plan%20%5B2%5D.png)", "plan [2].png"),
        ("![plan [2]](assets/plan [2].png)", "plan [2].png"),
        ("![[plan [2].png]]", "plan [2].png"),
        ("![[photo (1).png|300]]", "photo (1).png"),
        ("<img src=\"assets/photo%20(1).png\">", "photo (1).png"),
        ("![a](assets/a%20(1).png) ![b](assets/b%20[1]%20(2).png)", "b [1] (2).png"),
        ("![Map][map]\n\n[map]: assets/map%20(1).png \"Map\"", "map (1).png"),
        ("![Photo](assets/Photo.PNG)", "photo.png"),
        ("![](assets/plan[2](final).png)", "plan[2](final).png"),
        ("![](assets/plan%5B2%5D%28final%29.png)", "plan[2](final).png"),
        ("![plan [2](final)](assets/plan[2](final).png)", "plan[2](final).png"),
        ("![](assets/plan[2](final).png 'Title')", "plan[2](final).png"),
        ("![](assets/plan[2](final).png \"Smile :)\")", "plan[2](final).png"),
        ("![](assets/plan[2](final).png (Title))", "plan[2](final).png"),
        ("![](<assets/plan[2](final).png> 'Title')", "plan[2](final).png"),
        ("![](assets/a((1))[2].png)", "a((1))[2].png"),
        ("![](assets/plan\\[2\\]\\(final\\).png)", "plan[2](final).png"),
        ("![a](assets/a(1).png) ![b](assets/plan[2](final).png)", "plan[2](final).png"),
        ("![smile](assets/a(b.png)", "a(b.png"),
        ("![](assets/a)b.png)", "a)b.png"),
        ("[plan [2]]: assets/plan[2](final).png 'Title'", "plan[2](final).png"),
        ("<img src=\"assets/kid's [2](final).png\">", "kid's [2](final).png")
    ])
    func findsTheFileName(text: String, expected: String) {
        #expect(MarkdownFileNames.names(in: text).contains(expected))
    }

    @Test
    func limitsFallbackTargetsOnLongLineWithUnclosedLinks() {
        let repetitions = 100
        let line = String(repeating: "see [a](b (c [d](e.png) ", count: repetitions)
            + "![](assets/plan[2](final).png)"

        let targets = MarkdownFileNames.inlineLinkTargets(in: line)
        #expect(targets.count <= repetitions * 10)

        let names = MarkdownFileNames.names(in: line)
        #expect(names.contains("e.png"))
        #expect(names.contains("plan[2](final).png"))
    }

    @Test
    func limitsTrailingUnbalancedTargets() {
        let text = "![](assets/a)b.png" + String(repeating: ")", count: 40)

        let targets = MarkdownFileNames.inlineLinkTargets(in: text)
        #expect(targets.count <= 10)
        #expect(MarkdownFileNames.names(in: text).contains("a)b.png"))
    }
}

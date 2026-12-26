import Planner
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
        ("![Photo](assets/Photo.PNG)", "photo.png")
    ])
    func findsTheFileName(text: String, expected: String) {
        #expect(MarkdownFileNames.names(in: text).contains(expected))
    }
}

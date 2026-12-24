import Foundation

/// An edit to a note that is under way without the person making it. The note's editors wait for it to finish
/// before they read or save.
@MainActor
final class OutsideNoteEdit {
    let url: URL
    private let ending: AsyncStream<Never>.Continuation
    private let end: Task<Void, Never>

    init(url: URL) {
        self.url = url
        let (stream, continuation) = AsyncStream<Never>.makeStream()
        ending = continuation
        end = Task {
            for await _ in stream {}
        }
    }

    func finish() {
        ending.finish()
    }

    func waitUntilFinished() async {
        await end.value
    }
}

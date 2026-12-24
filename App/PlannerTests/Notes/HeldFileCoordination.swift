import Foundation

/// Holds a coordinated write or read on a file or folder on its own thread, as another process syncing it would.
final class HeldFileCoordination: @unchecked Sendable {
    private let acquired = DispatchSemaphore(value: 0)
    private let released = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var isReleased = false

    convenience init(writingAt url: URL) {
        self.init { hold in
            var error: NSError?
            NSFileCoordinator(filePresenter: nil).coordinate(
                writingItemAt: url, options: [], error: &error, byAccessor: hold
            )
        }
    }

    convenience init(readingAt url: URL) {
        self.init { hold in
            var error: NSError?
            NSFileCoordinator(filePresenter: nil).coordinate(
                readingItemAt: url, options: [], error: &error, byAccessor: hold
            )
        }
    }

    private init(coordinating coordinate: @escaping @Sendable ((URL) -> Void) -> Void) {
        let thread = Thread { [acquired, released] in
            coordinate { _ in
                acquired.signal()
                _ = released.wait(timeout: .now() + 10)
            }
        }
        thread.start()
        acquired.wait()
    }

    var hasReleased: Bool {
        lock.withLock { isReleased }
    }

    func release() {
        lock.withLock { isReleased = true }
        released.signal()
    }
}

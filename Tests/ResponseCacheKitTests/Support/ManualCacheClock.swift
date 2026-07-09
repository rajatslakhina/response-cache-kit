import Foundation
@testable import ResponseCacheKit

/// A `CacheClock` whose current time is set explicitly, so TTL-expiry tests
/// don't depend on real elapsed wall-clock time. `@unchecked Sendable` is
/// safe here because every test drives this clock single-threaded — set
/// `current`, then call into the actor under test, never both concurrently.
final class ManualCacheClock: CacheClock, @unchecked Sendable {
    var current: Date

    init(current: Date = Date(timeIntervalSince1970: 0)) {
        self.current = current
    }

    func now() -> Date { current }

    func advance(by seconds: TimeInterval) {
        current = current.addingTimeInterval(seconds)
    }
}

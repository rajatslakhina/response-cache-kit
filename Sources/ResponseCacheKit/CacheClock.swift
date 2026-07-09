import Foundation

/// Abstracts "what time is it" so TTL expiry can be driven deterministically
/// in tests instead of relying on real elapsed wall-clock time.
public protocol CacheClock: Sendable {
    func now() -> Date
}

/// The real system clock, used by default outside of tests.
public struct SystemCacheClock: CacheClock {
    public init() {}

    public func now() -> Date { Date() }
}

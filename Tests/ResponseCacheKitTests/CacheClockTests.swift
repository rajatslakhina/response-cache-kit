import XCTest
@testable import ResponseCacheKit

final class CacheClockTests: XCTestCase {
    func testSystemCacheClockReturnsCurrentTime() {
        let clock = SystemCacheClock()
        let before = Date()
        let now = clock.now()
        let after = Date()
        XCTAssertGreaterThanOrEqual(now, before)
        XCTAssertLessThanOrEqual(now, after)
    }
}

import XCTest
@testable import ResponseCacheKit

final class CacheStatisticsTests: XCTestCase {
    func testHitRateIsZeroWithNoLookups() {
        let stats = CacheStatistics()
        XCTAssertEqual(stats.hitRate, 0)
        XCTAssertEqual(stats.totalLookups, 0)
    }

    func testHitRateComputesFromHitsAndMisses() {
        var stats = CacheStatistics()
        stats.hits = 3
        stats.misses = 1
        XCTAssertEqual(stats.totalLookups, 4)
        XCTAssertEqual(stats.hitRate, 0.75, accuracy: 0.0001)
    }

    func testFormattedIncludesAllCounters() {
        var stats = CacheStatistics()
        stats.hits = 3
        stats.misses = 1
        stats.evictions = 2
        stats.expirations = 1
        stats.estimatedSavings = Decimal(string: "0.0063")!

        let report = stats.formatted()
        XCTAssertTrue(report.contains("Hits:        3"))
        XCTAssertTrue(report.contains("Misses:      1"))
        XCTAssertTrue(report.contains("Evictions:   2"))
        XCTAssertTrue(report.contains("Expirations: 1"))
        XCTAssertTrue(report.contains("75.0%"))
        XCTAssertTrue(report.contains("0.0063"))
    }
}

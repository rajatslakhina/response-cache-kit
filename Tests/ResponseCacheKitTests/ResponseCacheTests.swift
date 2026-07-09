import XCTest
@testable import ResponseCacheKit

/// A policy whose `evictionCandidate()` always returns nil, used to exercise
/// `ResponseCache.store`'s defensive guard for a policy that reports no
/// candidate despite the cache being full — a state normal usage can't
/// otherwise reach.
private struct AlwaysEmptyEvictionPolicy: EvictionPolicy {
    func recordInsertion(for key: String) {}
    func recordAccess(for key: String) {}
    func remove(_ key: String) {}
    func reset() {}
    func evictionCandidate() -> String? { nil }
}

final class ResponseCacheTests: XCTestCase {

    private func request(_ prompt: String) -> CacheableRequest {
        CacheableRequest(modelID: "gpt-4o", prompt: prompt)
    }

    // MARK: - Miss / hit

    func testLookupOnEmptyCacheIsAMiss() async {
        let cache = ResponseCache(capacity: 10, defaultTTL: 60)
        let result = await cache.response(for: request("hi"))
        XCTAssertNil(result)
        let stats = await cache.statistics()
        XCTAssertEqual(stats.misses, 1)
        XCTAssertEqual(stats.hits, 0)
    }

    func testStoreThenLookupIsAHit() async {
        let cache = ResponseCache(capacity: 10, defaultTTL: 60)
        let req = request("hi")
        await cache.store(CachedResponse(text: "hello", providerID: "cloud"), for: req, estimatedCost: 2)

        let result = await cache.response(for: req)
        XCTAssertEqual(result, CachedResponse(text: "hello", providerID: "cloud"))

        let stats = await cache.statistics()
        XCTAssertEqual(stats.hits, 1)
        XCTAssertEqual(stats.estimatedSavings, 2)
    }

    func testNonPositiveCapacityClampsToOne() async {
        let cache = ResponseCache(capacity: 0, defaultTTL: 60)
        let a = request("a")
        let b = request("b")
        await cache.store(CachedResponse(text: "A", providerID: "cloud"), for: a)
        await cache.store(CachedResponse(text: "B", providerID: "cloud"), for: b)

        let count = await cache.count
        XCTAssertEqual(count, 1)
    }

    func testDefaultInitUsesSystemClockAndLRU() async {
        // Exercises the default parameter values (SystemCacheClock, LRUEvictionPolicy,
        // ExactMatchKeyStrategy) rather than the explicit overrides used elsewhere.
        let cache = ResponseCache()
        let req = request("default params")
        await cache.store(CachedResponse(text: "ok", providerID: "cloud"), for: req)
        let result = await cache.response(for: req)
        XCTAssertEqual(result?.text, "ok")
    }

    // MARK: - TTL expiry

    func testEntryExpiresAfterTTL() async {
        let clock = ManualCacheClock()
        let cache = ResponseCache(capacity: 10, defaultTTL: 60, clock: clock)
        let req = request("hi")
        await cache.store(CachedResponse(text: "hello", providerID: "cloud"), for: req, ttl: 10)

        let beforeExpiry = await cache.response(for: req)
        XCTAssertNotNil(beforeExpiry)

        clock.advance(by: 11)
        let afterExpiry = await cache.response(for: req)
        XCTAssertNil(afterExpiry)

        let stats = await cache.statistics()
        XCTAssertEqual(stats.expirations, 1)
        XCTAssertEqual(stats.misses, 1)
    }

    func testEntryStillValidExactlyBeforeExpiry() async {
        let clock = ManualCacheClock()
        let cache = ResponseCache(capacity: 10, defaultTTL: 60, clock: clock)
        let req = request("hi")
        await cache.store(CachedResponse(text: "hello", providerID: "cloud"), for: req, ttl: 10)

        clock.advance(by: 9)
        let result = await cache.response(for: req)
        XCTAssertNotNil(result)
    }

    func testStoreWithoutExplicitTTLUsesDefaultTTL() async {
        let clock = ManualCacheClock()
        let cache = ResponseCache(capacity: 10, defaultTTL: 5, clock: clock)
        let req = request("hi")
        await cache.store(CachedResponse(text: "hello", providerID: "cloud"), for: req)

        clock.advance(by: 6)
        let result = await cache.response(for: req)
        XCTAssertNil(result)
    }

    // MARK: - Eviction

    func testEvictionUnderCapacityRemovesLeastRecentlyUsed() async {
        let cache = ResponseCache(capacity: 2, defaultTTL: 60, evictionPolicy: LRUEvictionPolicy())
        let a = request("a")
        let b = request("b")
        let c = request("c")

        await cache.store(CachedResponse(text: "A", providerID: "cloud"), for: a)
        await cache.store(CachedResponse(text: "B", providerID: "cloud"), for: b)
        // Cache is full; "a" is least-recently-used since it was never re-accessed.
        await cache.store(CachedResponse(text: "C", providerID: "cloud"), for: c)

        let resultA = await cache.response(for: a)
        let resultB = await cache.response(for: b)
        let resultC = await cache.response(for: c)
        XCTAssertNil(resultA)
        XCTAssertNotNil(resultB)
        XCTAssertNotNil(resultC)

        let stats = await cache.statistics()
        let count = await cache.count
        XCTAssertEqual(stats.evictions, 1)
        XCTAssertEqual(count, 2)
    }

    func testOverwritingAnExistingKeyDoesNotTriggerEviction() async {
        let cache = ResponseCache(capacity: 1, defaultTTL: 60)
        let a = request("a")
        await cache.store(CachedResponse(text: "A1", providerID: "cloud"), for: a)
        await cache.store(CachedResponse(text: "A2", providerID: "cloud"), for: a)

        let result = await cache.response(for: a)
        let evictions = await cache.statistics().evictions
        XCTAssertEqual(result?.text, "A2")
        XCTAssertEqual(evictions, 0)
    }

    func testStoreReturnsFalseWhenEvictionPolicyReportsNoCandidate() async {
        let cache = ResponseCache(capacity: 1, defaultTTL: 60, evictionPolicy: AlwaysEmptyEvictionPolicy())
        let a = request("a")
        let b = request("b")

        let firstInsert = await cache.store(CachedResponse(text: "A", providerID: "cloud"), for: a)
        XCTAssertTrue(firstInsert)

        // Cache is full and the policy refuses to name a victim: the store must
        // fail closed rather than silently exceeding `capacity`.
        let secondInsert = await cache.store(CachedResponse(text: "B", providerID: "cloud"), for: b)
        XCTAssertFalse(secondInsert)

        let result = await cache.response(for: b)
        XCTAssertNil(result)
    }

    // MARK: - Invalidate / clear / count

    func testInvalidateRemovesOnlyThatRequest() async {
        let cache = ResponseCache(capacity: 10, defaultTTL: 60)
        let a = request("a")
        let b = request("b")
        await cache.store(CachedResponse(text: "A", providerID: "cloud"), for: a)
        await cache.store(CachedResponse(text: "B", providerID: "cloud"), for: b)

        await cache.invalidate(a)

        let resultA = await cache.response(for: a)
        let resultB = await cache.response(for: b)
        XCTAssertNil(resultA)
        XCTAssertNotNil(resultB)
    }

    func testClearEmptiesStorageButPreservesStatistics() async {
        let cache = ResponseCache(capacity: 10, defaultTTL: 60)
        let a = request("a")
        await cache.store(CachedResponse(text: "A", providerID: "cloud"), for: a, estimatedCost: 5)
        _ = await cache.response(for: a)

        await cache.clear()

        let count = await cache.count
        let result = await cache.response(for: a)
        XCTAssertEqual(count, 0)
        // The lookup above counts as a fresh miss against the now-empty cache;
        // check the hit/savings recorded before clear() rather than after.
        XCTAssertNil(result)

        let stats = await cache.statistics()
        XCTAssertEqual(stats.hits, 1)
        XCTAssertEqual(stats.estimatedSavings, 5)
    }

    func testClearAllowsCacheToFillBackUpToCapacity() async {
        // Regression guard for eviction-policy/storage drift: after clear(),
        // the policy's own bookkeeping must also be empty, or a stale key
        // could be returned as an eviction candidate for a slot that's
        // already free.
        let cache = ResponseCache(capacity: 1, defaultTTL: 60)
        let a = request("a")
        let b = request("b")
        await cache.store(CachedResponse(text: "A", providerID: "cloud"), for: a)
        await cache.clear()

        let inserted = await cache.store(CachedResponse(text: "B", providerID: "cloud"), for: b)
        let evictions = await cache.statistics().evictions
        XCTAssertTrue(inserted)
        XCTAssertEqual(evictions, 0)
    }

    func testCountReflectsStoredEntries() async {
        let cache = ResponseCache(capacity: 10, defaultTTL: 60)
        let initialCount = await cache.count
        XCTAssertEqual(initialCount, 0)
        await cache.store(CachedResponse(text: "A", providerID: "cloud"), for: request("a"))
        let afterInsertCount = await cache.count
        XCTAssertEqual(afterInsertCount, 1)
    }
}

import XCTest
@testable import ResponseCacheKit

final class EvictionPolicyTests: XCTestCase {

    // MARK: - LRU

    func testLRUEvictionCandidateIsNilWhenEmpty() {
        let policy = LRUEvictionPolicy()
        XCTAssertNil(policy.evictionCandidate())
    }

    func testLRURecordInsertionActsAsAccess() {
        var policy = LRUEvictionPolicy()
        policy.recordInsertion(for: "a")
        policy.recordInsertion(for: "b")
        XCTAssertEqual(policy.evictionCandidate(), "a")
    }

    func testLRURecordAccessMovesKeyToMostRecentlyUsed() {
        var policy = LRUEvictionPolicy()
        policy.recordInsertion(for: "a")
        policy.recordInsertion(for: "b")
        policy.recordAccess(for: "a")
        XCTAssertEqual(policy.evictionCandidate(), "b")
    }

    func testLRURemoveDropsKeyFromOrder() {
        var policy = LRUEvictionPolicy()
        policy.recordInsertion(for: "a")
        policy.recordInsertion(for: "b")
        policy.remove("a")
        XCTAssertEqual(policy.evictionCandidate(), "b")
    }

    func testLRUResetClearsAllTrackedKeys() {
        var policy = LRUEvictionPolicy()
        policy.recordInsertion(for: "a")
        policy.reset()
        XCTAssertNil(policy.evictionCandidate())
    }

    // MARK: - FIFO

    func testFIFOEvictionCandidateIsNilWhenEmpty() {
        let policy = FIFOEvictionPolicy()
        XCTAssertNil(policy.evictionCandidate())
    }

    func testFIFOOrdersByInsertionOnly() {
        var policy = FIFOEvictionPolicy()
        policy.recordInsertion(for: "a")
        policy.recordInsertion(for: "b")
        XCTAssertEqual(policy.evictionCandidate(), "a")
    }

    func testFIFOIgnoresAccessOrder() {
        var policy = FIFOEvictionPolicy()
        policy.recordInsertion(for: "a")
        policy.recordInsertion(for: "b")
        policy.recordAccess(for: "a")
        // Unlike LRU, reading "a" does not protect it — FIFO still evicts "a" first.
        XCTAssertEqual(policy.evictionCandidate(), "a")
    }

    func testFIFODoesNotDuplicateAKeyInsertedTwice() {
        var policy = FIFOEvictionPolicy()
        policy.recordInsertion(for: "a")
        policy.recordInsertion(for: "a")
        policy.remove("a")
        XCTAssertNil(policy.evictionCandidate())
    }

    func testFIFORemoveDropsKeyFromOrder() {
        var policy = FIFOEvictionPolicy()
        policy.recordInsertion(for: "a")
        policy.recordInsertion(for: "b")
        policy.remove("a")
        XCTAssertEqual(policy.evictionCandidate(), "b")
    }

    func testFIFOResetClearsAllTrackedKeys() {
        var policy = FIFOEvictionPolicy()
        policy.recordInsertion(for: "a")
        policy.reset()
        XCTAssertNil(policy.evictionCandidate())
    }
}

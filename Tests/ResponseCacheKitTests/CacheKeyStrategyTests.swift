import XCTest
@testable import ResponseCacheKit

final class CacheKeyStrategyTests: XCTestCase {
    func testExactMatchProducesSameKeyForIdenticalRequests() {
        let strategy = ExactMatchKeyStrategy()
        let a = CacheableRequest(modelID: "gpt-4o", systemPrompt: "Be terse.", prompt: "Hi")
        let b = CacheableRequest(modelID: "gpt-4o", systemPrompt: "Be terse.", prompt: "Hi")
        XCTAssertEqual(strategy.key(for: a), strategy.key(for: b))
    }

    func testExactMatchDistinguishesCasingDifference() {
        let strategy = ExactMatchKeyStrategy()
        let a = CacheableRequest(modelID: "gpt-4o", prompt: "Hi")
        let b = CacheableRequest(modelID: "gpt-4o", prompt: "hi")
        XCTAssertNotEqual(strategy.key(for: a), strategy.key(for: b))
    }

    func testExactMatchHandlesNilSystemPrompt() {
        let strategy = ExactMatchKeyStrategy()
        let request = CacheableRequest(modelID: "gpt-4o", prompt: "Hi")
        XCTAssertFalse(strategy.key(for: request).isEmpty)
    }

    func testNormalizedCollapsesCasingAndWhitespace() {
        let strategy = NormalizedKeyStrategy()
        let a = CacheableRequest(modelID: "gpt-4o", prompt: "What is the capital of France?")
        let b = CacheableRequest(modelID: "gpt-4o", prompt: "  WHAT IS THE CAPITAL OF FRANCE?  \n")
        XCTAssertEqual(strategy.key(for: a), strategy.key(for: b))
    }

    func testNormalizedAlsoNormalizesSystemPrompt() {
        let strategy = NormalizedKeyStrategy()
        let a = CacheableRequest(modelID: "gpt-4o", systemPrompt: "Be Concise.", prompt: "Hi")
        let b = CacheableRequest(modelID: "gpt-4o", systemPrompt: "  be concise.  ", prompt: "Hi")
        XCTAssertEqual(strategy.key(for: a), strategy.key(for: b))
    }

    func testNormalizedDistinguishesGenuinelyDifferentPrompts() {
        let strategy = NormalizedKeyStrategy()
        let a = CacheableRequest(modelID: "gpt-4o", prompt: "What is the capital of France?")
        let b = CacheableRequest(modelID: "gpt-4o", prompt: "What is the capital of Spain?")
        XCTAssertNotEqual(strategy.key(for: a), strategy.key(for: b))
    }
}

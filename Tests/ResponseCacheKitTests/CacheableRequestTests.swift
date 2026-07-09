import XCTest
@testable import ResponseCacheKit

final class CacheableRequestTests: XCTestCase {
    func testStoresAllFields() {
        let request = CacheableRequest(modelID: "gpt-4o", systemPrompt: "Be concise.", prompt: "Hello")
        XCTAssertEqual(request.modelID, "gpt-4o")
        XCTAssertEqual(request.systemPrompt, "Be concise.")
        XCTAssertEqual(request.prompt, "Hello")
    }

    func testSystemPromptDefaultsToNil() {
        let request = CacheableRequest(modelID: "gpt-4o", prompt: "Hello")
        XCTAssertNil(request.systemPrompt)
    }

    func testEqualRequestsAreEqualAndHashEqually() {
        let a = CacheableRequest(modelID: "gpt-4o", prompt: "Hello")
        let b = CacheableRequest(modelID: "gpt-4o", prompt: "Hello")
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.hashValue, b.hashValue)
    }
}

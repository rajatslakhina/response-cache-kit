import XCTest
@testable import ResponseCacheKit

final class CachedResponseTests: XCTestCase {
    func testStoresAllFields() {
        let response = CachedResponse(text: "Paris.", providerID: "cloud")
        XCTAssertEqual(response.text, "Paris.")
        XCTAssertEqual(response.providerID, "cloud")
    }

    func testEquatable() {
        let a = CachedResponse(text: "Paris.", providerID: "cloud")
        let b = CachedResponse(text: "Paris.", providerID: "cloud")
        let c = CachedResponse(text: "London.", providerID: "cloud")
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
    }
}

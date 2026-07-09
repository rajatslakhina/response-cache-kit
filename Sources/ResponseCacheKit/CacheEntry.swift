import Foundation

/// Internal storage record: a cached response plus its lifetime and the cost
/// a hit against it avoids re-paying.
struct CacheEntry: Sendable {
    let response: CachedResponse
    let insertedAt: Date
    let expiresAt: Date
    let estimatedCost: Decimal
}

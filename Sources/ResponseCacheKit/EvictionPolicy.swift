import Foundation

/// Decides which entry to remove when the cache is at capacity and a new key
/// needs to be inserted. Conformers are plain (non-actor) value types mutated
/// only from within `ResponseCache`'s actor isolation, so a single writer is
/// always guaranteed even though the protocol itself has no isolation.
public protocol EvictionPolicy: Sendable {
    /// Called the first time a key is stored.
    mutating func recordInsertion(for key: String)
    /// Called whenever a stored key is read back.
    mutating func recordAccess(for key: String)
    /// Called when a key leaves the cache (expiry, invalidation, eviction).
    mutating func remove(_ key: String)
    /// Drops all tracked state, mirroring `ResponseCache.clear()`.
    mutating func reset()
    /// The key that should be evicted next, or `nil` if nothing is tracked.
    func evictionCandidate() -> String?
}

/// Evicts the least-recently-used key: an insertion counts as an access, so
/// an entry that is never read is evicted before one that keeps getting hit.
public struct LRUEvictionPolicy: EvictionPolicy {
    private var order: [String] = []

    public init() {}

    public mutating func recordInsertion(for key: String) {
        recordAccess(for: key)
    }

    public mutating func recordAccess(for key: String) {
        order.removeAll { $0 == key }
        order.append(key)
    }

    public mutating func remove(_ key: String) {
        order.removeAll { $0 == key }
    }

    public mutating func reset() {
        order.removeAll()
    }

    public func evictionCandidate() -> String? {
        order.first
    }
}

/// Evicts in strict insertion order regardless of how often a key is read
/// back — simpler and cheaper than LRU when access patterns don't matter.
public struct FIFOEvictionPolicy: EvictionPolicy {
    private var order: [String] = []

    public init() {}

    public mutating func recordInsertion(for key: String) {
        guard !order.contains(key) else { return }
        order.append(key)
    }

    public mutating func recordAccess(for key: String) {
        // Intentionally a no-op: FIFO orders purely by insertion, never by read.
    }

    public mutating func remove(_ key: String) {
        order.removeAll { $0 == key }
    }

    public mutating func reset() {
        order.removeAll()
    }

    public func evictionCandidate() -> String? {
        order.first
    }
}

import Foundation

/// An actor-isolated, capacity-bounded cache of LLM responses, keyed by a
/// pluggable `CacheKeyStrategy` and bounded by both a TTL and an eviction
/// policy. Every entry that expires or gets evicted is removed from both the
/// storage dictionary and the eviction policy's own bookkeeping in the same
/// step, so the two never drift out of sync.
public actor ResponseCache {
    private var storage: [String: CacheEntry] = [:]
    private var evictionPolicy: any EvictionPolicy
    private let keyStrategy: any CacheKeyStrategy
    private let clock: any CacheClock
    private let capacity: Int
    private let defaultTTL: TimeInterval
    private var stats = CacheStatistics()

    public init(
        capacity: Int = 500,
        defaultTTL: TimeInterval = 300,
        keyStrategy: any CacheKeyStrategy = ExactMatchKeyStrategy(),
        evictionPolicy: any EvictionPolicy = LRUEvictionPolicy(),
        clock: any CacheClock = SystemCacheClock()
    ) {
        // Clamped rather than a precondition: a misconfigured non-positive
        // capacity degrades to "cache at most one entry" instead of crashing
        // the caller's process over a config mistake.
        self.capacity = Swift.max(1, capacity)
        self.defaultTTL = defaultTTL
        self.keyStrategy = keyStrategy
        self.evictionPolicy = evictionPolicy
        self.clock = clock
    }

    /// Looks up a cached response. Returns `nil` on a miss, including when
    /// the stored entry has expired — an expired hit is treated identically
    /// to no entry at all, except that it also increments `expirations`.
    public func response(for request: CacheableRequest) -> CachedResponse? {
        let key = keyStrategy.key(for: request)
        guard let entry = storage[key] else {
            stats.misses += 1
            return nil
        }
        guard clock.now() < entry.expiresAt else {
            storage.removeValue(forKey: key)
            evictionPolicy.remove(key)
            stats.misses += 1
            stats.expirations += 1
            return nil
        }
        stats.hits += 1
        stats.estimatedSavings += entry.estimatedCost
        evictionPolicy.recordAccess(for: key)
        return entry.response
    }

    /// Stores a response for later lookup. If the cache is already at
    /// capacity and this is a new key, the eviction policy's current
    /// candidate is removed first. `estimatedCost` is the price a fresh call
    /// would have paid — it's credited to `estimatedSavings` on every future
    /// hit against this entry, not at store time.
    @discardableResult
    public func store(
        _ response: CachedResponse,
        for request: CacheableRequest,
        ttl: TimeInterval? = nil,
        estimatedCost: Decimal = 0
    ) -> Bool {
        let key = keyStrategy.key(for: request)
        let isNewKey = storage[key] == nil
        if isNewKey && storage.count >= capacity {
            guard let victim = evictionPolicy.evictionCandidate() else {
                // Unreachable under normal operation: every insertion is
                // paired with a recordInsertion call, so a full cache always
                // has a candidate. Guards against a corrupted policy state
                // rather than silently overrunning `capacity`.
                return false
            }
            storage.removeValue(forKey: victim)
            evictionPolicy.remove(victim)
            stats.evictions += 1
        }
        let now = clock.now()
        let effectiveTTL = ttl ?? defaultTTL
        storage[key] = CacheEntry(
            response: response,
            insertedAt: now,
            expiresAt: now.addingTimeInterval(effectiveTTL),
            estimatedCost: estimatedCost
        )
        evictionPolicy.recordInsertion(for: key)
        return true
    }

    /// Removes a single request's cached response, if present.
    public func invalidate(_ request: CacheableRequest) {
        let key = keyStrategy.key(for: request)
        storage.removeValue(forKey: key)
        evictionPolicy.remove(key)
    }

    /// Empties the cache's contents. Lifetime statistics are preserved —
    /// see the note on `CacheStatistics`.
    public func clear() {
        storage.removeAll()
        evictionPolicy.reset()
    }

    /// The number of entries currently stored (expired entries included
    /// until their next lookup or eviction pass removes them).
    public var count: Int { storage.count }

    public func statistics() -> CacheStatistics { stats }
}

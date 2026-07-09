import Foundation

/// A running, lifetime snapshot of how well the cache is performing.
/// `clear()` empties the cache's contents but intentionally leaves these
/// counters untouched — they answer "how much has this cache saved so far",
/// which stays meaningful across a content reset.
public struct CacheStatistics: Sendable, Equatable {
    public var hits: Int = 0
    public var misses: Int = 0
    public var evictions: Int = 0
    public var expirations: Int = 0
    public var estimatedSavings: Decimal = 0

    public init() {}

    public var totalLookups: Int { hits + misses }

    public var hitRate: Double {
        totalLookups == 0 ? 0 : Double(hits) / Double(totalLookups)
    }

    public func formatted() -> String {
        let ratePercent = String(format: "%.1f", hitRate * 100)
        return """
        Cache Statistics
        -----------------
        Hits:        \(hits)
        Misses:      \(misses)
        Evictions:   \(evictions)
        Expirations: \(expirations)
        Hit rate:    \(ratePercent)%
        Saved:       $\(estimatedSavings)
        """
    }
}

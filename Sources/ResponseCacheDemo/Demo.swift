import Foundation
import ResponseCacheKit

@main
struct Demo {
    static func main() async {
        print("== ResponseCacheKit demo ==\n")

        await runExactMatchDemo()
        await runNormalizedKeyDemo()
        await runEvictionDemo()
        await runTTLDemo()
    }

    // MARK: - 1. Exact-match caching of a repeated request

    static func runExactMatchDemo() async {
        print("--- 1. Exact-match cache: the same request asked 4 times ---")
        let cache = ResponseCache(capacity: 100, defaultTTL: 60)
        let request = CacheableRequest(
            modelID: "gpt-4o",
            prompt: "Summarize the Swift 6 concurrency model in one sentence."
        )

        if await cache.response(for: request) == nil {
            print("Request 1: MISS — calling provider...")
            let response = CachedResponse(
                text: "Swift 6 concurrency uses actors and Sendable checking to rule out data races at compile time.",
                providerID: "cloud"
            )
            // Written as an exact Decimal fraction (not a float literal) to
            // avoid inheriting binary floating-point imprecision — see the
            // same convention in TokenMeterKit's PricingRegistry.
            let costPerCall = Decimal(21) / Decimal(10_000)
            await cache.store(response, for: request, estimatedCost: costPerCall)
            print("  \(response.text)")
        }

        for attempt in 2...4 {
            if let cached = await cache.response(for: request) {
                print("Request \(attempt): HIT  — \(cached.text)")
            }
        }

        print(await cache.statistics().formatted())
        print()
    }

    // MARK: - 2. Normalized keys collapse near-duplicate prompts

    static func runNormalizedKeyDemo() async {
        print("--- 2. Normalized-key cache: casing/whitespace variants of one question ---")
        let cache = ResponseCache(capacity: 50, defaultTTL: 60, keyStrategy: NormalizedKeyStrategy())
        let variants = [
            "What is the capital of France?",
            "what is the capital of france?",
            "  What Is The Capital Of France?  \n"
        ]

        for (index, prompt) in variants.enumerated() {
            let request = CacheableRequest(modelID: "gpt-4o", prompt: prompt)
            if let cached = await cache.response(for: request) {
                print("Variant \(index + 1) (\"\(prompt.debugDescription)\"): HIT — \(cached.text)")
            } else {
                print("Variant \(index + 1) (\"\(prompt.debugDescription)\"): MISS — calling provider...")
                let response = CachedResponse(text: "Paris.", providerID: "cloud")
                let costPerCall = Decimal(8) / Decimal(10_000)
                await cache.store(response, for: request, estimatedCost: costPerCall)
            }
        }

        print(await cache.statistics().formatted())
        print()
    }

    // MARK: - 3. Capacity eviction under LRU

    static func runEvictionDemo() async {
        print("--- 3. LRU eviction: capacity 3, four distinct prompts ---")
        let cache = ResponseCache(capacity: 3, defaultTTL: 60, evictionPolicy: LRUEvictionPolicy())
        let prompts = ["A", "B", "C"].map { CacheableRequest(modelID: "gpt-4o", prompt: "prompt-\($0)") }

        for (label, request) in zip(["A", "B", "C"], prompts) {
            await cache.store(CachedResponse(text: "answer-\(label)", providerID: "cloud"), for: request)
        }
        print("Inserted A, B, C (cache full at capacity 3).")

        _ = await cache.response(for: prompts[0])
        print("Read A back, marking it most-recently-used.")

        let requestD = CacheableRequest(modelID: "gpt-4o", prompt: "prompt-D")
        await cache.store(CachedResponse(text: "answer-D", providerID: "cloud"), for: requestD)
        print("Inserted D — cache must evict its least-recently-used entry to make room.")

        for (label, request) in zip(["A", "B", "C", "D"], prompts + [requestD]) {
            let outcome = await cache.response(for: request) != nil ? "present" : "evicted"
            print("  \(label): \(outcome)")
        }

        print(await cache.statistics().formatted())
        print()
    }

    // MARK: - 4. Real TTL expiry

    static func runTTLDemo() async {
        print("--- 4. TTL expiry: a 300ms entry, read before and after it lapses ---")
        let cache = ResponseCache(capacity: 10, defaultTTL: 300)
        let request = CacheableRequest(modelID: "gpt-4o", prompt: "What year is it?")
        let costPerCall = Decimal(5) / Decimal(10_000)
        let response = CachedResponse(text: "2026.", providerID: "cloud")
        await cache.store(response, for: request, ttl: 0.3, estimatedCost: costPerCall)

        let immediate = await cache.response(for: request) != nil
        print("Read immediately after store: \(immediate ? "HIT" : "MISS")")

        try? await Task.sleep(nanoseconds: 400_000_000)

        let afterExpiry = await cache.response(for: request) != nil
        print("Read after 400ms (TTL was 300ms): \(afterExpiry ? "HIT" : "MISS — entry expired")")

        print(await cache.statistics().formatted())
    }
}

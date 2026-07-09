# ResponseCacheKit

Actor-based **response caching** for LLM apps in Swift. Prompt/response caching is
one of the most direct cost-reduction levers available to any AI feature — a
repeated or near-repeated question shouldn't re-pay for a fresh model call.
ResponseCacheKit sits alongside [`ProviderGatewayKit`](https://github.com/rajatslakhina/foundation-model-provider-gateway)
and [`TokenMeterKit`](https://github.com/rajatslakhina/token-meter-kit): the gateway
decides which provider answers a turn, the cache decides whether it needs to ask
a provider at all.

It is transport-agnostic and dependency-free. Any request/response pair can be
cached regardless of which provider produced it, so it drops straight into a
gateway-routed pipeline in front of `ProviderRouter`.

![Architecture](Screenshots/architecture.png)

## Why it pairs with ProviderGatewayKit

`ProviderGatewayKit` routes a turn to the best available provider and fails over
when one trips its circuit breaker — but every routed call still costs money and
latency. Sitting `ResponseCache` in front of that router means a repeated
question, or a semantically-identical one with different casing or whitespace,
short-circuits before any provider is touched at all. Every hit is credited
against `estimatedSavings`, giving you a running answer to "how much has caching
actually saved this session."

## Features

- `ResponseCache` — the `actor` entry point: capacity-bounded, TTL-aware storage with pluggable eviction and key strategies.
- `CacheKeyStrategy` — `ExactMatchKeyStrategy` (byte-identical requests only) and `NormalizedKeyStrategy` (also collapses casing/whitespace variants of the same prompt).
- `EvictionPolicy` — `LRUEvictionPolicy` (evicts the least-recently-read entry) and `FIFOEvictionPolicy` (evicts in strict insertion order).
- `CacheClock` — the one-method protocol that makes TTL expiry deterministic in tests instead of depending on real elapsed time.
- `CacheStatistics` — hits, misses, evictions, expirations, hit rate, and cumulative `estimatedSavings`, with a `formatted()` report.

## Installation

Add the package to your `Package.swift`:

```swift
.package(url: "https://github.com/rajatslakhina/response-cache-kit.git", from: "1.0.0")
```

Then add `"ResponseCacheKit"` to your target's dependencies.

## Usage

```swift
import ResponseCacheKit

let cache = ResponseCache(capacity: 500, defaultTTL: 300) // 5-minute TTL, LRU eviction

let request = CacheableRequest(modelID: "gpt-4o", prompt: "Summarize this document.")

if let cached = await cache.response(for: request) {
    print("Cache hit:", cached.text)
} else {
    // let response = try await router.send(request) — call your real provider here
    let response = CachedResponse(text: "…", providerID: "cloud")
    await cache.store(response, for: request, estimatedCost: 0.0021)
}

print(await cache.statistics().formatted())
```

Collapse near-duplicate prompts (different casing, incidental whitespace) into
the same cache entry:

```swift
let cache = ResponseCache(capacity: 500, defaultTTL: 300, keyStrategy: NormalizedKeyStrategy())
```

## Demo

A runnable command-line demo is included:

```bash
swift run ResponseCacheDemo
```

It walks through four scenarios end-to-end against a real cache instance —
a repeated request hitting on subsequent calls, normalized-key collapsing of
near-duplicate prompts, LRU eviction under a capacity limit, and a real 300ms
TTL actually lapsing — and prints the resulting statistics after each:

![Demo output](Screenshots/demo.png)

## Quality

- **Build:** `swift build` — clean, zero warnings.
- **Tests:** `swift test` — 40 tests, full XCTest suite.
- **Coverage:** 100% line/function/region coverage of the `ResponseCacheKit` library target.
- **Lint:** `swiftlint lint --strict` — zero violations.

![Test, coverage and lint results](Screenshots/tests.png)

## Architecture

ResponseCacheKit follows the same protocol-oriented, actor-based design as
ProviderGatewayKit and TokenMeterKit:

- **Value types** (`CacheableRequest`, `CachedResponse`, `CacheStatistics`) are immutable-by-default and `Sendable`.
- **An actor** (`ResponseCache`) serializes all shared mutable state — storage, eviction bookkeeping, and statistics.
- **Protocols** (`CacheKeyStrategy`, `EvictionPolicy`, `CacheClock`) are the only integration seams: how requests are matched, what gets evicted first, and what time it is are all independently swappable.

A capacity-non-positive `init` argument clamps to 1 rather than crashing —
misconfiguration degrades the cache instead of taking down the caller's process.

## License

MIT © 2026 Rajat S. Lakhina. See [LICENSE](LICENSE).

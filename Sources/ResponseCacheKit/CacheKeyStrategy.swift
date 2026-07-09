import Foundation

/// Derives the cache key for a request. Different strategies trade lookup
/// precision for hit rate: an exact strategy only collides on byte-identical
/// requests, while a normalized strategy also collides on requests that
/// differ only in casing or incidental whitespace.
public protocol CacheKeyStrategy: Sendable {
    func key(for request: CacheableRequest) -> String
}

/// Unit-separator delimiter keeps field boundaries unambiguous even if a
/// prompt or system prompt happens to contain a literal pipe character.
private let fieldSeparator = "\u{1F}"

/// Two requests collide only if every field matches exactly.
public struct ExactMatchKeyStrategy: CacheKeyStrategy {
    public init() {}

    public func key(for request: CacheableRequest) -> String {
        [request.modelID, request.systemPrompt ?? "", request.prompt]
            .joined(separator: fieldSeparator)
    }
}

/// Requests collide if they match after trimming surrounding whitespace and
/// lowercasing — useful when semantically identical prompts arrive with
/// incidental formatting differences (trailing newline, different casing).
public struct NormalizedKeyStrategy: CacheKeyStrategy {
    public init() {}

    public func key(for request: CacheableRequest) -> String {
        [request.modelID, normalize(request.systemPrompt ?? ""), normalize(request.prompt)]
            .joined(separator: fieldSeparator)
    }

    private func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

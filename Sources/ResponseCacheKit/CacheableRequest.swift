import Foundation

/// A single request whose response is a candidate for caching.
public struct CacheableRequest: Sendable, Hashable {
    public let modelID: String
    public let systemPrompt: String?
    public let prompt: String

    public init(modelID: String, systemPrompt: String? = nil, prompt: String) {
        self.modelID = modelID
        self.systemPrompt = systemPrompt
        self.prompt = prompt
    }
}

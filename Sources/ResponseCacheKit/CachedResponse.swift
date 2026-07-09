import Foundation

/// A provider response stored in the cache and returned verbatim on a hit.
public struct CachedResponse: Sendable, Equatable {
    public let text: String
    public let providerID: String

    public init(text: String, providerID: String) {
        self.text = text
        self.providerID = providerID
    }
}

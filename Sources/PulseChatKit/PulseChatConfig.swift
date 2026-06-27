import Foundation

/// Configuration for the SDK. The host app keeps its own auth; the SDK is
/// auth-agnostic and obtains short-lived Pulse session tokens via `tokenProvider`
/// (which the host's backend mints server-side using its tenant API key).
public struct PulseChatConfig: Sendable {
    /// Pulse API origin, e.g. `https://pulse-api-yvz0.onrender.com`.
    public let baseURL: URL

    /// Returns the current Pulse session token (or nil if unavailable).
    public let tokenProvider: @Sendable () async -> String?

    /// Optional: given the stale token, returns a fresh pair. Called on a 401.
    /// If nil, the SDK falls back to calling `tokenProvider` again on a 401.
    public let tokenRefresher: (@Sendable (_ stale: String) async throws -> Tokens)?

    public struct Tokens: Sendable {
        public let access: String
        public let refresh: String
        public init(access: String, refresh: String) {
            self.access = access
            self.refresh = refresh
        }
    }

    public init(
        baseURL: URL = URL(string: "https://pulse-api-yvz0.onrender.com")!,
        tokenProvider: @escaping @Sendable () async -> String?,
        tokenRefresher: (@Sendable (_ stale: String) async throws -> Tokens)? = nil
    ) {
        self.baseURL = baseURL
        self.tokenProvider = tokenProvider
        self.tokenRefresher = tokenRefresher
    }
}

public enum PulseChatError: Error, Sendable {
    case notAuthenticated
    case invalidResponse
    case http(status: Int, body: String)
    case decoding(String)
}

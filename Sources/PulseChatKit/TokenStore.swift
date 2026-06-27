import Foundation

/// Caches the current session token and coordinates refresh-on-401, so the host's
/// `tokenProvider` / `tokenRefresher` are the single source of auth truth.
actor TokenStore {
    private let config: PulseChatConfig
    private var cached: String?

    init(config: PulseChatConfig) {
        self.config = config
    }

    /// Current token (cached, else fetched from the provider).
    func current() async -> String? {
        if let cached { return cached }
        let token = await config.tokenProvider()
        cached = token
        return token
    }

    /// Force a new token after a 401: try the refresher with the stale token,
    /// otherwise re-ask the provider.
    func refresh() async -> String? {
        if let stale = cached, let refresher = config.tokenRefresher,
           let tokens = try? await refresher(stale) {
            cached = tokens.access
            return tokens.access
        }
        let token = await config.tokenProvider()
        cached = token
        return token
    }
}

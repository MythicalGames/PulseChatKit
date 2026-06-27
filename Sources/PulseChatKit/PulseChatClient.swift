import Foundation

/// Async REST client for Pulse chat. Auth-agnostic: it attaches the session token
/// from the host-supplied provider and refreshes once on a 401. Talks to the
/// user-facing `/channels` API + `/upload/image`.
public final class PulseChatClient: Sendable {
    private let endpoints: Endpoints
    private let tokens: TokenStore
    private let session: URLSession
    private let decoder: JSONDecoder

    public init(config: PulseChatConfig, session: URLSession = .shared) {
        self.endpoints = Endpoints(baseURL: config.baseURL)
        self.tokens = TokenStore(config: config)
        self.session = session
        self.decoder = JSONDecoder()
    }

    // MARK: - Conversations & channels

    public func getConversations() async throws -> [Conversation] {
        try await getData(endpoints.conversations, as: [Conversation].self)
    }

    public func getChannelMembers(channelID: String) async throws -> [ChannelMember] {
        try await getData(endpoints.channelMembers(channelID), as: [ChannelMember].self)
    }

    public func getReadStatus(channelID: String) async throws -> [ReadStatus] {
        try await getData(endpoints.readStatus(channelID), as: [ReadStatus].self)
    }

    /// Create a group DM. Returns the new channel id.
    public func createGroupDM(memberIDs: [String], name: String? = nil) async throws -> String {
        // NOTE: request body field names to verify against the live API.
        var body: [String: Any] = ["member_ids": memberIDs]
        if let name { body["name"] = name }
        let resp = try await sendData(endpoints.createGroupDM, method: "POST", json: body, as: CreateGroupDMResponse.self)
        return resp.channelID
    }

    // MARK: - Messages

    public func getMessages(channelID: String, cursor: String? = nil, limit: Int = 50) async throws -> MessagePage {
        let url = endpoints.messages(channelID, cursor: cursor, limit: limit)
        let (data, _) = try await perform(URLRequest(url: url))
        let page = try decode(PaginatedResponse<Message>.self, from: data)
        return MessagePage(messages: page.data, nextCursor: page.meta?.nextCursor, hasMore: page.meta?.hasMore ?? false)
    }

    public func sendMessage(channelID: String, content: String, contentType: String = "text", metadata: [String: String]? = nil) async throws -> Message {
        var body: [String: Any] = ["content": content, "content_type": contentType]
        if let metadata { body["metadata"] = metadata }
        return try await sendData(endpoints.sendMessage(channelID), method: "POST", json: body, as: Message.self)
    }

    public func markRead(channelID: String, messageID: String? = nil) async throws {
        var body: [String: Any] = [:]
        if let messageID { body["message_id"] = messageID } // NOTE: verify field name
        _ = try await sendRaw(endpoints.read(channelID), method: "POST", json: body)
    }

    // MARK: - Reactions

    public func addReaction(channelID: String, messageID: String, emoji: String) async throws {
        _ = try await sendRaw(endpoints.addReaction(channelID, messageID), method: "POST", json: ["emoji": emoji])
    }

    public func removeReaction(channelID: String, messageID: String, emoji: String) async throws {
        var req = URLRequest(url: endpoints.removeReaction(channelID, messageID, emoji))
        req.httpMethod = "DELETE"
        _ = try await perform(req)
    }

    // MARK: - Image upload

    /// Uploads an image and returns its public URL. Send it as a message with
    /// `contentType: "image"` and the returned URL as the content.
    public func uploadImage(_ imageData: Data, filename: String, mimeType: String = "image/jpeg") async throws -> String {
        let boundary = "Boundary-\(UUID().uuidString)"
        var req = URLRequest(url: endpoints.uploadImage)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        var body = Data()
        let field = "file" // NOTE: verify the multipart field name against the upload handler
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"\(field)\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(imageData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        req.httpBody = body
        let (data, _) = try await perform(req)
        struct UploadResult: Codable, Sendable { let url: String }
        return try decode(APIResponse<UploadResult>.self, from: data).data.url
    }

    // MARK: - Internals

    private func getData<T: Codable & Sendable>(_ url: URL, as type: T.Type) async throws -> T {
        let (data, _) = try await perform(URLRequest(url: url))
        return try decode(APIResponse<T>.self, from: data).data
    }

    private func sendData<T: Codable & Sendable>(_ url: URL, method: String, json: [String: Any], as type: T.Type) async throws -> T {
        let (data, _) = try await sendRaw(url, method: method, json: json)
        return try decode(APIResponse<T>.self, from: data).data
    }

    private func sendRaw(_ url: URL, method: String, json: [String: Any]) async throws -> (Data, HTTPURLResponse) {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: json)
        return try await perform(req)
    }

    /// Executes a request with the session token, refreshing once on a 401.
    private func perform(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        var req = request
        if let token = await tokens.current() {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw PulseChatError.invalidResponse }

        if http.statusCode == 401 {
            guard let fresh = await tokens.refresh() else { throw PulseChatError.notAuthenticated }
            var retry = request
            retry.setValue("Bearer \(fresh)", forHTTPHeaderField: "Authorization")
            let (data2, response2) = try await session.data(for: retry)
            guard let http2 = response2 as? HTTPURLResponse else { throw PulseChatError.invalidResponse }
            try throwIfError(http2, data2)
            return (data2, http2)
        }

        try throwIfError(http, data)
        return (data, http)
    }

    private func throwIfError(_ http: HTTPURLResponse, _ data: Data) throws {
        guard (200..<300).contains(http.statusCode) else {
            throw PulseChatError.http(status: http.statusCode, body: String(data: data, encoding: .utf8) ?? "")
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do { return try decoder.decode(type, from: data) }
        catch { throw PulseChatError.decoding("\(type): \(error)") }
    }
}

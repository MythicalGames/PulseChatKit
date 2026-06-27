import Foundation

/// Realtime chat events. Decoded from the Pulse WS envelope `{ type, channel_id, data }`.
public enum ChatSocketEvent: Sendable {
    case connected
    case disconnected
    case messageCreated(Message)
    case messageUpdated(Message)
    case messageDeleted(channelID: String, messageID: String)
    case reactionAdded(ReactionEvent)
    case reactionRemoved(ReactionEvent)
    case typing(channelID: String, userID: String)
    case channelRead(channelID: String, userID: String)
    /// Any event type not otherwise modeled, with the raw payload.
    case other(type: String, channelID: String?, payload: Data)
}

/// Manages the Pulse chat WebSocket: connects with the session token, subscribes
/// to channels, surfaces decoded events via `events`, and reconnects with backoff.
public actor PulseChatSocket {
    public nonisolated let events: AsyncStream<ChatSocketEvent>
    private let continuation: AsyncStream<ChatSocketEvent>.Continuation

    private let endpoints: Endpoints
    private let tokens: TokenStore
    private let session: URLSession
    private let decoder = JSONDecoder()

    private var task: URLSessionWebSocketTask?
    private var subscribed: Set<String> = []
    private var running = false
    private var backoff: UInt64 = 1

    public init(config: PulseChatConfig, session: URLSession = .shared) {
        self.endpoints = Endpoints(baseURL: config.baseURL)
        self.tokens = TokenStore(config: config)
        self.session = session
        let (stream, cont) = AsyncStream<ChatSocketEvent>.makeStream()
        self.events = stream
        self.continuation = cont
    }

    public func connect() async {
        guard !running else { return }
        running = true
        await openConnection()
    }

    public func disconnect() {
        running = false
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        continuation.yield(.disconnected)
    }

    public func subscribe(channelID: String) async {
        subscribed.insert(channelID)
        await send(["type": "subscribe", "channel_id": channelID])
    }

    public func unsubscribe(channelID: String) async {
        subscribed.remove(channelID)
        await send(["type": "unsubscribe", "channel_id": channelID])
    }

    // MARK: - Internals

    private func openConnection() async {
        guard running else { return }
        guard let token = await tokens.current() else {
            // No token yet — retry shortly.
            await scheduleReconnect()
            return
        }
        let ws = session.webSocketTask(with: endpoints.webSocket(token: token))
        task = ws
        ws.resume()
        continuation.yield(.connected)
        backoff = 1
        // Re-subscribe to any channels from a previous connection.
        for id in subscribed { await send(["type": "subscribe", "channel_id": id]) }
        await receiveLoop()
    }

    private func receiveLoop() async {
        guard let ws = task else { return }
        do {
            while running {
                let message = try await ws.receive()
                switch message {
                case .string(let text): handle(Data(text.utf8))
                case .data(let data): handle(data)
                @unknown default: break
                }
            }
        } catch {
            if running { await scheduleReconnect() }
        }
    }

    private func scheduleReconnect() async {
        guard running else { return }
        let delay = min(backoff, 30)
        backoff = min(backoff * 2, 30)
        try? await Task.sleep(nanoseconds: delay * 1_000_000_000)
        await openConnection()
    }

    private func send(_ payload: [String: Any]) async {
        guard let ws = task, let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8) else { return }
        try? await ws.send(.string(text))
    }

    private struct Envelope: Decodable {
        let type: String
        let channelID: String?
        let data: AnyDecodable?
        enum CodingKeys: String, CodingKey {
            case type, data
            case channelID = "channel_id"
        }
    }

    /// Wrapper that retains the raw JSON of the `data` field for typed re-decoding.
    private struct AnyDecodable: Decodable {
        let raw: Data
        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let json = try? container.decode(JSONValue.self) {
                raw = (try? JSONEncoder().encode(json)) ?? Data()
            } else {
                raw = Data()
            }
        }
    }

    private func handle(_ data: Data) {
        guard let env = try? decoder.decode(Envelope.self, from: data) else { return }
        let payload = env.data?.raw ?? Data()
        switch env.type {
        case "message.created":
            if let m = try? decoder.decode(Message.self, from: payload) { continuation.yield(.messageCreated(m)) }
        case "message.updated":
            if let m = try? decoder.decode(Message.self, from: payload) { continuation.yield(.messageUpdated(m)) }
        case "reaction.added":
            if let r = try? decoder.decode(ReactionEvent.self, from: payload) { continuation.yield(.reactionAdded(r)) }
        case "reaction.removed":
            if let r = try? decoder.decode(ReactionEvent.self, from: payload) { continuation.yield(.reactionRemoved(r)) }
        default:
            continuation.yield(.other(type: env.type, channelID: env.channelID, payload: payload))
        }
    }
}

/// Minimal JSON value used to round-trip an arbitrary `data` payload.
enum JSONValue: Codable, Sendable {
    case string(String), number(Double), bool(Bool), object([String: JSONValue]), array([JSONValue]), null

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let o = try? c.decode([String: JSONValue].self) { self = .object(o) }
        else if let a = try? c.decode([JSONValue].self) { self = .array(a) }
        else { self = .null }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .bool(let b): try c.encode(b)
        case .object(let o): try c.encode(o)
        case .array(let a): try c.encode(a)
        case .null: try c.encodeNil()
        }
    }
}

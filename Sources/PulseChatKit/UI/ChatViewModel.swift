import Foundation
import Observation

/// Drives a single chat thread: loads history, streams realtime events, sends,
/// and toggles reactions. Host UIs can use this directly or via `ChatView`.
@MainActor
@Observable
public final class ChatViewModel {
    public private(set) var messages: [Message] = []
    public private(set) var isLoading = false
    public private(set) var errorText: String?
    public var draft: String = ""

    public let channelID: String
    public let currentUserID: String
    private let client: PulseChatClient
    private let socket: PulseChatSocket
    private var listenTask: Task<Void, Never>?

    public init(channelID: String, currentUserID: String, client: PulseChatClient, socket: PulseChatSocket) {
        self.channelID = channelID
        self.currentUserID = currentUserID
        self.client = client
        self.socket = socket
    }

    public func start() async {
        await load()
        await socket.connect()
        await socket.subscribe(channelID: channelID)
        listenTask = Task { [weak self] in
            guard let self else { return }
            for await event in socket.events {
                self.handle(event)
            }
        }
    }

    public func stop() {
        listenTask?.cancel()
        listenTask = nil
    }

    public func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            // API returns newest-first; display oldest -> newest.
            let page = try await client.getMessages(channelID: channelID)
            messages = page.messages.reversed()
        } catch {
            errorText = "\(error)"
        }
    }

    public func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        do {
            let sent = try await client.sendMessage(channelID: channelID, content: text)
            append(sent)
        } catch {
            errorText = "\(error)"
        }
    }

    public func toggleReaction(messageID: String, emoji: String) async {
        guard let idx = messages.firstIndex(where: { $0.id == messageID }) else { return }
        let mine = messages[idx].reactions?.first(where: { $0.emoji == emoji })?.userReacted ?? false

        // Optimistic update so the pill appears/disappears instantly. The socket
        // echo of our own event is idempotent (see applyReaction), and we roll
        // back here if the REST call fails.
        applyReaction(messageID: messageID, emoji: emoji, userID: currentUserID, handle: nil, added: !mine)
        do {
            if mine {
                try await client.removeReaction(channelID: channelID, messageID: messageID, emoji: emoji)
            } else {
                try await client.addReaction(channelID: channelID, messageID: messageID, emoji: emoji)
            }
        } catch {
            applyReaction(messageID: messageID, emoji: emoji, userID: currentUserID, handle: nil, added: mine)
            errorText = "\(error)"
        }
    }

    private func handle(_ event: ChatSocketEvent) {
        switch event {
        case .messageCreated(let m) where m.channelID == channelID:
            append(m)
        case .messageUpdated(let m) where m.channelID == channelID:
            if let idx = messages.firstIndex(where: { $0.id == m.id }) { messages[idx] = m }
        case .reactionAdded(let r):
            applyReaction(messageID: r.messageID, emoji: r.emoji, userID: r.userID, handle: r.handle, added: true)
        case .reactionRemoved(let r):
            applyReaction(messageID: r.messageID, emoji: r.emoji, userID: r.userID, handle: r.handle, added: false)
        default:
            break
        }
    }

    /// Applies a single reaction add/remove to the target message's `reactions`.
    /// Delegates to the pure `ReactionReducer` (see it for idempotency semantics).
    private func applyReaction(messageID: String, emoji: String, userID: String, handle: String?, added: Bool) {
        messages = ReactionReducer.apply(
            to: messages,
            messageID: messageID,
            emoji: emoji,
            userID: userID,
            handle: handle,
            currentUserID: currentUserID,
            added: added
        )
    }

    private func append(_ message: Message) {
        guard !messages.contains(where: { $0.id == message.id }) else { return }
        messages.append(message)
    }
}

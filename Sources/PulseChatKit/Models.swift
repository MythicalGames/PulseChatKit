import Foundation

// Chat models, extracted from the Pulse iOS app. Plain Codable value types — the
// snake_case CodingKeys match the Pulse REST API. Public so host apps can read them.

public struct Message: Codable, Identifiable, Sendable {
    public let id: String
    public let channelID: String
    public let sender: MessageSender
    public let replyToID: String?
    public let content: String?
    public let contentType: String
    public let metadata: MessageMetadata?
    public let editedAt: String?
    public let deletedAt: String?
    public let createdAt: String
    public var reactions: [ReactionSummary]?

    public var isDeleted: Bool { deletedAt != nil }

    enum CodingKeys: String, CodingKey {
        case id, sender, content, metadata, reactions
        case channelID = "channel_id"
        case replyToID = "reply_to_id"
        case contentType = "content_type"
        case editedAt = "edited_at"
        case deletedAt = "deleted_at"
        case createdAt = "created_at"
    }
}

/// Flexible metadata container that handles mixed JSON value types.
public struct MessageMetadata: Codable, Sendable {
    private var storage: [String: AnyCodableValue]

    public subscript(_ key: String) -> String? {
        storage[key]?.stringValue
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        storage = (try? container.decode([String: AnyCodableValue].self)) ?? [:]
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(storage)
    }
}

public enum AnyCodableValue: Codable, Sendable {
    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)
    case null

    public var stringValue: String? {
        switch self {
        case .string(let s): return s
        case .int(let i): return String(i)
        case .double(let d): return String(d)
        case .bool(let b): return String(b)
        case .null: return nil
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let s = try? container.decode(String.self) { self = .string(s) }
        else if let i = try? container.decode(Int.self) { self = .int(i) }
        else if let d = try? container.decode(Double.self) { self = .double(d) }
        else if let b = try? container.decode(Bool.self) { self = .bool(b) }
        else if container.decodeNil() { self = .null }
        else { self = .null }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let s): try container.encode(s)
        case .int(let i): try container.encode(i)
        case .double(let d): try container.encode(d)
        case .bool(let b): try container.encode(b)
        case .null: try container.encodeNil()
        }
    }
}

public struct ReactionSummary: Codable, Sendable, Identifiable {
    public let emoji: String
    public let count: Int
    public let users: [String]
    public let userReacted: Bool

    public var id: String { emoji }

    enum CodingKeys: String, CodingKey {
        case emoji, count, users
        case userReacted = "user_reacted"
    }

    /// Public memberwise initializer so host apps can build/mutate summaries
    /// locally (e.g. optimistic reaction updates) without refetching the channel.
    public init(emoji: String, count: Int, users: [String], userReacted: Bool) {
        self.emoji = emoji
        self.count = count
        self.users = users
        self.userReacted = userReacted
    }
}

public struct ReactionEvent: Codable, Sendable {
    public let messageID: String
    public let userID: String
    public let handle: String?
    public let emoji: String

    enum CodingKeys: String, CodingKey {
        case messageID = "message_id"
        case userID = "user_id"
        case handle, emoji
    }
}

public struct MessageSender: Codable, Sendable, Identifiable {
    public let id: String
    public let handle: String
    public let displayName: String?
    public let avatarURL: String?

    enum CodingKeys: String, CodingKey {
        case id, handle
        case displayName = "display_name"
        case avatarURL = "avatar_url"
    }
}

public struct Channel: Codable, Identifiable, Sendable {
    public let id: String
    public let type: String
    public let name: String?
    public let description: String?
    public let avatarURL: String?
    public let isPublic: Bool
    public let memberCount: Int
    public let createdAt: String
    public let lastMessage: MessagePreview?
    public let unread: Bool

    enum CodingKeys: String, CodingKey {
        case id, type, name, description, unread
        case avatarURL = "avatar_url"
        case isPublic = "is_public"
        case memberCount = "member_count"
        case createdAt = "created_at"
        case lastMessage = "last_message"
    }

    public var displayName: String { name ?? "Unnamed Channel" }
}

public struct MessagePreview: Codable, Sendable {
    public let id: String
    public let content: String?
    public let senderID: String
    public let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id, content
        case senderID = "sender_id"
        case createdAt = "created_at"
    }
}

public struct Conversation: Codable, Identifiable, Sendable {
    public let id: String
    public let type: String
    public let name: String?
    public let avatarURL: String?
    public let memberCount: Int
    public let createdAt: String
    public let lastMessage: MessagePreview?
    public let unread: Bool
    public let members: [ChannelMember]

    enum CodingKeys: String, CodingKey {
        case id, type, name, unread, members
        case avatarURL = "avatar_url"
        case memberCount = "member_count"
        case createdAt = "created_at"
        case lastMessage = "last_message"
    }

    public var displayName: String {
        if let name, !name.isEmpty { return name }
        let others = members.map { $0.displayName ?? $0.handle }
        return others.isEmpty ? "Group" : others.joined(separator: ", ")
    }

    public var isDM: Bool { type == "DM" }
    public var isGroupDM: Bool { type == "GROUP_DM" }
}

public struct CreateGroupDMResponse: Codable, Sendable {
    public let channelID: String

    enum CodingKeys: String, CodingKey {
        case channelID = "channel_id"
    }
}

public struct ReadStatus: Codable, Sendable, Identifiable {
    public let userID: String
    public let handle: String
    public let lastReadMessageID: String?

    public var id: String { userID }

    enum CodingKeys: String, CodingKey {
        case handle
        case userID = "user_id"
        case lastReadMessageID = "last_read_message_id"
    }
}

public struct ChannelMember: Codable, Identifiable, Sendable {
    public let userID: String
    public let handle: String
    public let displayName: String?
    public let avatarURL: String?
    public let role: String
    public let joinedAt: String

    public var id: String { userID }

    enum CodingKeys: String, CodingKey {
        case handle, role
        case userID = "user_id"
        case displayName = "display_name"
        case avatarURL = "avatar_url"
        case joinedAt = "joined_at"
    }
}

public struct ChatUser: Codable, Identifiable, Sendable {
    public let id: String
    public let handle: String
    public let displayName: String?
    public let avatarURL: String?

    enum CodingKeys: String, CodingKey {
        case id, handle
        case displayName = "display_name"
        case avatarURL = "avatar_url"
    }
}

// MARK: - REST envelopes (internal)

struct APIResponse<T: Codable & Sendable>: Codable, Sendable {
    let data: T
}

struct PaginatedResponse<T: Codable & Sendable>: Codable, Sendable {
    let data: [T]
    let meta: PaginationMeta?
}

struct PaginationMeta: Codable, Sendable {
    let nextCursor: String?
    let hasMore: Bool?

    enum CodingKeys: String, CodingKey {
        case nextCursor = "next_cursor"
        case hasMore = "has_more"
    }
}

/// A page of messages returned by `getMessages`.
public struct MessagePage: Sendable {
    public let messages: [Message]
    public let nextCursor: String?
    public let hasMore: Bool
}

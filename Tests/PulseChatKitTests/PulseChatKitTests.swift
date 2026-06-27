import XCTest
@testable import PulseChatKit

final class PulseChatKitTests: XCTestCase {

    func testDecodeMessageFromAPIShape() throws {
        let json = """
        {
          "id": "m1",
          "channel_id": "c1",
          "sender": { "id": "u1", "handle": "alice", "display_name": "Alice", "avatar_url": null },
          "reply_to_id": null,
          "content": "gg wp",
          "content_type": "text",
          "metadata": { "gif_id": "abc", "w": 200 },
          "edited_at": null,
          "deleted_at": null,
          "created_at": "2026-06-26T00:00:00Z",
          "reactions": [ { "emoji": "🔥", "count": 2, "users": ["u1","u2"], "user_reacted": true } ]
        }
        """.data(using: .utf8)!

        let msg = try JSONDecoder().decode(Message.self, from: json)
        XCTAssertEqual(msg.id, "m1")
        XCTAssertEqual(msg.channelID, "c1")
        XCTAssertEqual(msg.sender.handle, "alice")
        XCTAssertEqual(msg.content, "gg wp")
        XCTAssertEqual(msg.metadata?["gif_id"], "abc")
        XCTAssertEqual(msg.metadata?["w"], "200")
        XCTAssertEqual(msg.reactions?.first?.emoji, "🔥")
        XCTAssertEqual(msg.reactions?.first?.userReacted, true)
        XCTAssertFalse(msg.isDeleted)
    }

    func testDecodePaginatedMessages() throws {
        let json = """
        { "data": [], "meta": { "next_cursor": "abc", "has_more": true } }
        """.data(using: .utf8)!
        let page = try JSONDecoder().decode(PaginatedResponse<Message>.self, from: json)
        XCTAssertEqual(page.meta?.nextCursor, "abc")
        XCTAssertEqual(page.meta?.hasMore, true)
    }

    func testUsernameColorIsStable() {
        let theme = DefaultChatTheme()
        XCTAssertEqual(theme.usernameColor(for: "u1"), theme.usernameColor(for: "u1"))
    }

    func testWebSocketURLScheme() {
        let ep = Endpoints(baseURL: URL(string: "https://api.example.com")!)
        let ws = ep.webSocket(token: "tok")
        XCTAssertTrue(ws.absoluteString.hasPrefix("wss://api.example.com/ws"))
        XCTAssertTrue(ws.absoluteString.contains("token=tok"))
    }
}

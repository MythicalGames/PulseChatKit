import Foundation

/// Builds Pulse chat URLs against a configurable base. Mirrors the user-facing
/// `/channels` REST surface + `/upload/image` + the `/ws` socket.
struct Endpoints: Sendable {
    let baseURL: URL

    private func url(_ path: String) -> URL {
        baseURL.appendingPathComponent(path)
    }

    var conversations: URL { url("channels/conversations") }
    var createGroupDM: URL { url("channels/group-dm") }
    func channel(_ id: String) -> URL { url("channels/\(id)") }
    func channelMembers(_ id: String) -> URL { url("channels/\(id)/members") }
    func removeMember(_ channelID: String, _ userID: String) -> URL { url("channels/\(channelID)/members/\(userID)") }
    func read(_ id: String) -> URL { url("channels/\(id)/read") }
    func readStatus(_ id: String) -> URL { url("channels/\(id)/read-status") }
    func sendMessage(_ channelID: String) -> URL { url("channels/\(channelID)/messages") }

    func messages(_ channelID: String, cursor: String?, limit: Int) -> URL {
        var comps = URLComponents(url: url("channels/\(channelID)/messages"), resolvingAgainstBaseURL: false)!
        var items = [URLQueryItem(name: "limit", value: String(limit))]
        if let cursor { items.append(URLQueryItem(name: "cursor", value: cursor)) }
        comps.queryItems = items
        return comps.url!
    }

    func addReaction(_ channelID: String, _ messageID: String) -> URL {
        url("channels/\(channelID)/messages/\(messageID)/reactions")
    }

    func removeReaction(_ channelID: String, _ messageID: String, _ emoji: String) -> URL {
        let encoded = emoji.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? emoji
        return url("channels/\(channelID)/messages/\(messageID)/reactions/\(encoded)")
    }

    var uploadImage: URL { url("upload/image") }

    func webSocket(token: String) -> URL {
        var comps = URLComponents(url: url("ws"), resolvingAgainstBaseURL: false)!
        if comps.scheme == "https" { comps.scheme = "wss" }
        else if comps.scheme == "http" { comps.scheme = "ws" }
        comps.queryItems = [URLQueryItem(name: "token", value: token)]
        return comps.url!
    }
}

import Foundation

/// Pure reaction-application logic, factored out of `ChatViewModel` so it can be
/// unit-tested without a live socket or network. Mirrors the server's summary
/// shape: `users` holds reactor handles and `count` == number of reactors.
enum ReactionReducer {
    /// Returns a copy of `messages` with the reaction add/remove applied to the
    /// target message (matched by id). Idempotent for the current user's own
    /// actions (dedupes on `userReacted`) and for other users (dedupes on
    /// `handle`), so an optimistic update followed by its echoed socket event
    /// nets to a single change. Unknown `messageID` returns the input unchanged.
    static func apply(
        to messages: [Message],
        messageID: String,
        emoji: String,
        userID: String,
        handle: String?,
        currentUserID: String,
        added: Bool
    ) -> [Message] {
        guard let idx = messages.firstIndex(where: { $0.id == messageID }) else { return messages }
        let isMine = userID == currentUserID
        var out = messages
        var reactions = out[idx].reactions ?? []
        let existingIdx = reactions.firstIndex(where: { $0.emoji == emoji })

        // Idempotency for our own actions: the optimistic update already moved
        // local state, so a re-applied (echoed) event is a no-op.
        if isMine {
            let already = existingIdx.map { reactions[$0].userReacted } ?? false
            if added == already { return messages }
        }

        if let rIdx = existingIdx {
            let existing = reactions[rIdx]
            var users = existing.users
            var count = existing.count
            if added {
                if let h = handle, !h.isEmpty {
                    if !users.contains(h) { users.append(h); count += 1 }
                } else {
                    count += 1
                }
            } else {
                if let h = handle, let hi = users.firstIndex(of: h) {
                    users.remove(at: hi)
                }
                count -= 1
            }
            count = max(0, count)
            let userReacted = isMine ? added : existing.userReacted
            if count == 0 {
                reactions.remove(at: rIdx)
            } else {
                reactions[rIdx] = ReactionSummary(emoji: emoji, count: count, users: users, userReacted: userReacted)
            }
        } else if added {
            let users = (handle?.isEmpty == false) ? [handle!] : []
            reactions.append(ReactionSummary(emoji: emoji, count: 1, users: users, userReacted: isMine))
        }

        out[idx].reactions = reactions.isEmpty ? nil : reactions
        return out
    }
}

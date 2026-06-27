import SwiftUI
import Observation

@MainActor
@Observable
public final class ConversationsViewModel {
    public private(set) var conversations: [Conversation] = []
    public private(set) var isLoading = false
    public private(set) var errorText: String?

    private let client: PulseChatClient

    public init(client: PulseChatClient) { self.client = client }

    public func load() async {
        isLoading = true
        defer { isLoading = false }
        do { conversations = try await client.getConversations() }
        catch { errorText = "\(error)" }
    }
}

/// Drop-in conversations list. Themeable via `.chatTheme(_:)`. The host handles
/// navigation through `onOpen` (typically by pushing a `ChatView`).
public struct ConversationsView: View {
    @State private var model: ConversationsViewModel
    let onOpen: (Conversation) -> Void
    @Environment(\.chatTheme) private var theme

    public init(client: PulseChatClient, onOpen: @escaping (Conversation) -> Void) {
        _model = State(initialValue: ConversationsViewModel(client: client))
        self.onOpen = onOpen
    }

    public var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(model.conversations) { convo in
                    Button { onOpen(convo) } label: { row(convo) }
                        .buttonStyle(.plain)
                    Divider().overlay(theme.surface)
                }
            }
        }
        .background(theme.background.ignoresSafeArea())
        .overlay {
            if model.isLoading && model.conversations.isEmpty { ProgressView() }
        }
        .task { await model.load() }
        .refreshable { await model.load() }
    }

    private func row(_ convo: Conversation) -> some View {
        HStack(spacing: 12) {
            AvatarView(url: convo.avatarURL, fallback: convo.displayName, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(convo.displayName)
                    .font(theme.font(convo.unread ? .semibold : .medium, 16))
                    .foregroundStyle(theme.textPrimary)
                    .lineLimit(1)
                if let preview = convo.lastMessage?.content {
                    Text(preview)
                        .font(theme.font(.regular, 14))
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            if convo.unread {
                Circle().fill(theme.accentColor).frame(width: 10, height: 10)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

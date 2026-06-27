import SwiftUI

/// Drop-in chat thread. Themeable via `.chatTheme(_:)`. Inject a configured
/// `PulseChatClient` + `PulseChatSocket` and the current user's id.
public struct ChatView: View {
    @State private var model: ChatViewModel
    @Environment(\.chatTheme) private var theme

    public init(channelID: String, currentUserID: String, client: PulseChatClient, socket: PulseChatSocket) {
        _model = State(initialValue: ChatViewModel(
            channelID: channelID, currentUserID: currentUserID, client: client, socket: socket
        ))
    }

    public var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(model.messages) { message in
                            MessageBubble(
                                message: message,
                                isOwn: message.sender.id == model.currentUserID,
                                onReactToggle: { emoji in
                                    Task { await model.toggleReaction(messageID: message.id, emoji: emoji) }
                                }
                            )
                            .id(message.id)
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                }
                .onChange(of: model.messages.count) {
                    if let last = model.messages.last?.id {
                        withAnimation { proxy.scrollTo(last, anchor: .bottom) }
                    }
                }
            }

            MessageComposer(text: $model.draft) { _ in
                Task { await model.send() }
            }
        }
        .background(theme.background.ignoresSafeArea())
        .task { await model.start() }
        .onDisappear { model.stop() }
    }
}

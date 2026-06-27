import SwiftUI

/// A single themed message row. Content-type aware (text/emoji, image, gif, link)
/// with reactions. App-specific surfaces (trade widgets, in-app browser, profile
/// sheets) are intentionally omitted; instead the host wires optional callbacks.
public struct MessageBubble: View {
    let message: Message
    let isOwn: Bool
    let showSender: Bool
    let onReactToggle: ((String) -> Void)?
    let onTapSender: ((String) -> Void)?

    @Environment(\.chatTheme) private var theme
    @Environment(\.openURL) private var openURL

    public init(
        message: Message,
        isOwn: Bool,
        showSender: Bool = true,
        onReactToggle: ((String) -> Void)? = nil,
        onTapSender: ((String) -> Void)? = nil
    ) {
        self.message = message
        self.isOwn = isOwn
        self.showSender = showSender
        self.onReactToggle = onReactToggle
        self.onTapSender = onTapSender
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if isOwn { Spacer(minLength: 40) }
            if !isOwn && showSender {
                Button { onTapSender?(message.sender.id) } label: {
                    AvatarView(url: message.sender.avatarURL, fallback: message.sender.handle, size: 32)
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: isOwn ? .trailing : .leading, spacing: 3) {
                if !isOwn && showSender {
                    Text(message.sender.displayName ?? message.sender.handle)
                        .font(theme.font(.semibold, 12))
                        .foregroundStyle(theme.usernameColor(for: message.sender.id))
                }
                bubble
                if let reactions = message.reactions, !reactions.isEmpty {
                    ReactionBar(reactions: reactions) { emoji in onReactToggle?(emoji) }
                }
            }

            if !isOwn { Spacer(minLength: 40) }
        }
    }

    @ViewBuilder private var bubble: some View {
        Group {
            if message.isDeleted {
                Text("message deleted")
                    .font(theme.font(.regular, 14)).italic()
                    .foregroundStyle(theme.textMuted)
            } else {
                switch message.contentType {
                case "image": imageContent(urlString: imageURL)
                case "gif":   imageContent(urlString: gifURL)
                case "link":  linkContent
                default:      textContent
                }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(isOwn ? theme.bubbleOutgoing : theme.bubbleIncoming)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contextMenu { reactionMenu }
    }

    private var textContent: some View {
        let text = message.content ?? ""
        let emojiOnly = !text.isEmpty && text.unicodeScalars.allSatisfy { $0.properties.isEmoji || $0 == " " }
        return Text(text)
            .font(theme.font(.regular, emojiOnly ? 34 : 16))
            .foregroundStyle(isOwn ? theme.bubbleTextOutgoing : theme.bubbleTextIncoming)
            .textSelection(.enabled)
    }

    @ViewBuilder private func imageContent(urlString: String?) -> some View {
        if let urlString, let url = URL(string: urlString) {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                ProgressView().frame(width: 160, height: 120)
            }
            .frame(maxWidth: 240, maxHeight: 240)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else {
            textContent
        }
    }

    private var linkContent: some View {
        let urlString = message.content ?? ""
        return Button {
            if let url = URL(string: urlString) { openURL(url) }
        } label: {
            Text(message.metadata?["title"] ?? urlString)
                .font(theme.font(.regular, 16))
                .underline()
                .foregroundStyle(isOwn ? theme.bubbleTextOutgoing : theme.accentColor)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var reactionMenu: some View {
        if let onReactToggle {
            ForEach(["👍", "❤️", "😂", "🔥", "🎉"], id: \.self) { emoji in
                Button { onReactToggle(emoji) } label: { Text(emoji) }
            }
        }
    }

    private var imageURL: String? { message.metadata?["image_url"] ?? message.content }
    private var gifURL: String? { message.metadata?["gif_url"] ?? message.metadata?["url"] ?? message.content }
}

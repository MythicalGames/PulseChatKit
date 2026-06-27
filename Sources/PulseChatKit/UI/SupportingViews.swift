import SwiftUI

/// Circular avatar with a themed initial fallback.
public struct AvatarView: View {
    let url: String?
    let fallback: String
    let size: CGFloat
    @Environment(\.chatTheme) private var theme

    public init(url: String?, fallback: String, size: CGFloat = 36) {
        self.url = url
        self.fallback = fallback
        self.size = size
    }

    public var body: some View {
        Group {
            if let url, let parsed = URL(string: url) {
                AsyncImage(url: parsed) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    initials
                }
            } else {
                initials
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private var initials: some View {
        ZStack {
            theme.accentColor.opacity(0.25)
            Text(String(fallback.prefix(1)).uppercased())
                .font(theme.font(.semibold, size * 0.42))
                .foregroundStyle(theme.textPrimary)
        }
    }
}

/// A simple wrapping layout (e.g. for reaction pills).
public struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    public init(spacing: CGFloat = 6) { self.spacing = spacing }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for sub in subviews {
            let s = sub.sizeThatFits(.unspecified)
            if x + s.width > maxWidth {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            x += s.width + spacing
            rowHeight = max(rowHeight, s.height)
        }
        return CGSize(width: maxWidth == .infinity ? x : maxWidth, height: y + rowHeight)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for sub in subviews {
            let s = sub.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX {
                x = bounds.minX; y += rowHeight + spacing; rowHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowHeight = max(rowHeight, s.height)
        }
    }
}

/// Themed reaction pills under a message; tapping toggles the caller's reaction.
public struct ReactionBar: View {
    let reactions: [ReactionSummary]
    let onTap: (String) -> Void
    @Environment(\.chatTheme) private var theme

    public init(reactions: [ReactionSummary], onTap: @escaping (String) -> Void) {
        self.reactions = reactions
        self.onTap = onTap
    }

    public var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(reactions) { r in
                Button { onTap(r.emoji) } label: {
                    HStack(spacing: 3) {
                        Text(r.emoji)
                        Text("\(r.count)").font(theme.font(.medium, 12)).foregroundStyle(theme.textSecondary)
                    }
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(r.userReacted ? theme.accentColor.opacity(0.25) : theme.surface)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

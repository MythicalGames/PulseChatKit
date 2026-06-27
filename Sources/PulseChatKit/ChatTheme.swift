import SwiftUI

/// The host app implements `ChatTheme` to make the drop-in chat UI match its own
/// look. No Pulse styling is baked into the SDK — every color/font the chat views
/// use comes from here. Defaults are provided so a host can override only what it
/// cares about.
public protocol ChatTheme: Sendable {
    var accentColor: Color { get }
    var background: Color { get }
    var surface: Color { get }
    var inputBackground: Color { get }
    var textPrimary: Color { get }
    var textSecondary: Color { get }
    var textMuted: Color { get }
    var bubbleIncoming: Color { get }
    var bubbleOutgoing: Color { get }
    var bubbleTextIncoming: Color { get }
    var bubbleTextOutgoing: Color { get }
    var errorColor: Color { get }

    /// Resolve a font for a given weight/size so hosts can supply a custom typeface.
    func font(_ weight: Font.Weight, _ size: CGFloat) -> Font

    /// Deterministic per-user color for usernames in group chats.
    func usernameColor(for userID: String) -> Color
}

public extension ChatTheme {
    var background: Color { Color(white: 0.06) }
    var surface: Color { Color(white: 0.12) }
    var inputBackground: Color { Color(white: 0.16) }
    var textPrimary: Color { .primary }
    var textSecondary: Color { .secondary }
    var textMuted: Color { Color(white: 0.5) }
    var bubbleIncoming: Color { Color(white: 0.18) }
    var bubbleOutgoing: Color { accentColor }
    var bubbleTextIncoming: Color { .primary }
    var bubbleTextOutgoing: Color { .white }
    var errorColor: Color { .red }

    func font(_ weight: Font.Weight, _ size: CGFloat) -> Font {
        .system(size: size, weight: weight)
    }

    func usernameColor(for userID: String) -> Color {
        // Stable hue from the user id so the same user is always the same color.
        var hash: UInt64 = 1469598103934665603
        for byte in userID.utf8 { hash = (hash ^ UInt64(byte)) &* 1099511628211 }
        let hue = Double(hash % 360) / 360.0
        return Color(hue: hue, saturation: 0.55, brightness: 0.85)
    }
}

/// A minimal default theme. Host apps should supply their own to match their app.
public struct DefaultChatTheme: ChatTheme {
    public var accentColor: Color
    public init(accentColor: Color = .blue) { self.accentColor = accentColor }
}

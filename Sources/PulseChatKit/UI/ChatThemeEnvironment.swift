import SwiftUI

private struct ChatThemeKey: EnvironmentKey {
    static let defaultValue: ChatTheme = DefaultChatTheme()
}

public extension EnvironmentValues {
    /// The theme the SDK's drop-in chat views render with. Host apps inject their
    /// own via `.chatTheme(_:)` so the UI matches the app.
    var chatTheme: ChatTheme {
        get { self[ChatThemeKey.self] }
        set { self[ChatThemeKey.self] = newValue }
    }
}

public extension View {
    /// Apply a host-provided theme to the chat views in this hierarchy.
    func chatTheme(_ theme: ChatTheme) -> some View {
        environment(\.chatTheme, theme)
    }
}

import SwiftUI

/// Themed message input bar. Emoji come for free via the system keyboard; the
/// optional attach button lets the host present its own image picker and then
/// call back with the chosen data.
public struct MessageComposer: View {
    @Binding var text: String
    let placeholder: String
    let onSend: (String) -> Void
    let onAttach: (() -> Void)?

    @Environment(\.chatTheme) private var theme

    public init(
        text: Binding<String>,
        placeholder: String = "Message",
        onAttach: (() -> Void)? = nil,
        onSend: @escaping (String) -> Void
    ) {
        self._text = text
        self.placeholder = placeholder
        self.onAttach = onAttach
        self.onSend = onSend
    }

    public var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if let onAttach {
                Button(action: onAttach) {
                    Image(systemName: "photo")
                        .font(theme.font(.regular, 18))
                        .foregroundStyle(theme.textSecondary)
                }
                .buttonStyle(.plain)
            }

            TextField(placeholder, text: $text, axis: .vertical)
                .font(theme.font(.regular, 16))
                .foregroundStyle(theme.textPrimary)
                .lineLimit(1...5)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(theme.inputBackground)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            Button(action: send) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(theme.font(.regular, 28))
                    .foregroundStyle(canSend ? theme.accentColor : theme.textMuted)
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(theme.background)
    }

    private var canSend: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func send() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onSend(trimmed)
        text = ""
    }
}

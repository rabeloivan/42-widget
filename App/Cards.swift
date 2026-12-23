import SwiftUI

/// A title over its cards.
struct CardSection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).padding(.leading, 4).accessibilityAddTraits(.isHeader)
            content
        }
    }
}

/// A name on the left and its value or control on the right.
struct SettingRow<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    private var isText: Bool { Content.self == Text.self }

    var body: some View {
        HStack {
            // A control has its own label for VoiceOver.
            Text(title).foregroundStyle(.secondary).accessibilityHidden(!isText)
            Spacer(minLength: 12)
            content.labelsHidden().fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.trailing)
        }
        .frame(minHeight: 24)
        .accessibilityElement(children: isText ? .combine : .contain)
    }
}

/// A line that explains the card it is in.
struct CardNote: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

struct PillButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var isPrimary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.semibold))
            .foregroundStyle(isPrimary ? AnyShapeStyle(.paceBackground) : AnyShapeStyle(.primary))
            .padding(.horizontal, 16)
            .frame(minHeight: 32)
            .background(isPrimary ? AnyShapeStyle(.primary) : AnyShapeStyle(.pacePanel), in: Capsule(style: .circular))
            .overlay { Capsule(style: .circular).strokeBorder(.paceHairline) }
            .contentShape(.capsule)
            .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.7 : 1)
    }
}

extension View {
    /// A card with the wider margins of the window.
    func settingsCard() -> some View { padding(.horizontal, 4).padding(.vertical, 6).card() }
}

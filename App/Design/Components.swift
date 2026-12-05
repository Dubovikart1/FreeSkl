import SwiftUI
import FreeSklCore

struct Card<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                Color(.secondarySystemBackground),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
    }
}

struct MarkBadge: View {
    let mark: MarkValue

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(foreground)
            .frame(minWidth: 34, minHeight: 34)
            .padding(.horizontal, mark.isNumeric ? 4 : 8)
            .background(
                background,
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
    }

    private var title: String {
        if mark.isNumeric {
            return mark.numeric.map(String.init).joined(separator: "/")
        }
        if !mark.raw.isEmpty {
            return mark.raw
        }
        switch mark.kind {
        case .absent: return "Н"
        case .pass: return "З"
        case .exempt: return "О"
        case .mastered: return "О"
        case .notTaken: return "—"
        case .unknown: return "?"
        case .single, .double: return mark.raw
        }
    }

    private var foreground: Color {
        if mark.isNumeric { return Color(hex: 0x2ECC71) }
        switch mark.kind {
        case .absent: return .red
        case .pass: return .green
        case .exempt: return .blue
        case .mastered: return .purple
        case .notTaken, .unknown: return .secondary
        case .single, .double: return .primary
        }
    }

    private var background: Color {
        if mark.isNumeric { return Color(hex: 0x2ECC71).opacity(0.15) }
        switch mark.kind {
        case .absent: return Color.red.opacity(0.12)
        case .pass: return Color.green.opacity(0.15)
        case .exempt: return Color.blue.opacity(0.12)
        case .mastered: return Color.purple.opacity(0.12)
        case .notTaken, .unknown: return Color.secondary.opacity(0.12)
        case .single, .double: return Color.primary.opacity(0.08)
        }
    }
}

struct Pill: View {
    let text: String
    var tint: Color = .accentColor

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(tint.opacity(0.15), in: Capsule())
    }
}

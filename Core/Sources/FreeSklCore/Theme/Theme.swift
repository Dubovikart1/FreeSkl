import Foundation

public enum ThemeMode: String, Codable, CaseIterable, Sendable {
    case dark
    case light
    case system

    public static let `default`: ThemeMode = .dark
}

public struct AccentPreset: Codable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let hex: UInt32

    public init(id: String, name: String, hex: UInt32) {
        self.id = id
        self.name = name
        self.hex = hex
    }
}

public enum ThemePresets {
    public static let defaultAccentId = "green"

    public static let accents: [AccentPreset] = [
        AccentPreset(id: "green", name: "Зелёный", hex: 0x2ECC71),
        AccentPreset(id: "blue", name: "Синий", hex: 0x3498DB),
        AccentPreset(id: "purple", name: "Фиолетовый", hex: 0x9B59B6),
        AccentPreset(id: "orange", name: "Оранжевый", hex: 0xE67E22),
        AccentPreset(id: "red", name: "Красный", hex: 0xE74C3C),
    ]
}

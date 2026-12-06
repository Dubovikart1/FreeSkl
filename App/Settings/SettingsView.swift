import SwiftUI
import FreeSklCore

enum ThemeSettings {
    static let themeKey = "app.themeMode"
    static let accentKey = "app.accentId"

    static func mode(from raw: String) -> ThemeMode {
        ThemeMode(rawValue: raw) ?? .default
    }

    static func accent(from id: String) -> AccentPreset {
        ThemePresets.accents.first { $0.id == id }
            ?? ThemePresets.accents.first { $0.id == ThemePresets.defaultAccentId }
            ?? AccentPreset(id: ThemePresets.defaultAccentId, name: "Зелёный", hex: 0x2ECC71)
    }

    static func colorScheme(for mode: ThemeMode) -> ColorScheme? {
        switch mode {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }
}

extension ThemeMode {
    var displayName: String {
        switch self {
        case .dark: return "Тёмная"
        case .light: return "Светлая"
        case .system: return "Системная"
        }
    }
}

struct SettingsView: View {
    let model: AppModel

    @AppStorage(ThemeSettings.themeKey) private var themeRaw = ThemeMode.default.rawValue
    @AppStorage(ThemeSettings.accentKey) private var accentId = ThemePresets.defaultAccentId

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }

    private var childSelection: Binding<String> {
        Binding(
            get: { model.activeChild?.profileId ?? "" },
            set: { newId in
                guard let child = model.children.first(where: { ($0.profileId ?? "") == newId }) else {
                    return
                }
                Task { await model.selectChild(child) }
            }
        )
    }

    var body: some View {
        List {
            Section("Тема") {
                Picker("Тема", selection: $themeRaw) {
                    ForEach(ThemeMode.allCases, id: \.rawValue) { mode in
                        Text(mode.displayName).tag(mode.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Акцентный цвет") {
                ForEach(ThemePresets.accents, id: \.id) { preset in
                    Button {
                        accentId = preset.id
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(FreeSklTheme.color(for: preset))
                                .frame(width: 22, height: 22)
                            Text(preset.name)
                                .foregroundStyle(.primary)
                            Spacer()
                            if accentId == preset.id {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                            }
                        }
                    }
                }
            }

            if model.children.count > 1 {
                Section("Ребёнок") {
                    Picker("Ребёнок", selection: childSelection) {
                        ForEach(Array(model.children.enumerated()), id: \.offset) { _, child in
                            Text(child.name ?? child.profileId ?? "Ребёнок")
                                .tag(child.profileId ?? "")
                        }
                    }
                }
            }

            Section {
                Button("Выйти", role: .destructive) {
                    model.logout()
                }
            }

            Section("О приложении") {
                HStack {
                    Text("Версия")
                    Spacer()
                    Text(version)
                        .foregroundStyle(.secondary)
                }
                Text("By Artem Dubovik")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("FreeSkl — неофициальный клиент, не связан с ГАИЦ/Минобразования")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Настройки")
    }
}

#Preview("Настройки — тёмная") {
    NavigationStack {
        SettingsView(model: AppModel())
    }
    .preferredColorScheme(.dark)
}

#Preview("Настройки — светлая") {
    NavigationStack {
        SettingsView(model: AppModel())
    }
    .preferredColorScheme(.light)
}

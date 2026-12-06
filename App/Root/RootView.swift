import SwiftUI
import FreeSklCore

struct RootView: View {
    let model: AppModel

    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(ThemeSettings.themeKey) private var themeRaw = ThemeMode.default.rawValue
    @AppStorage(ThemeSettings.accentKey) private var accentId = ThemePresets.defaultAccentId

    private var themeMode: ThemeMode {
        ThemeSettings.mode(from: themeRaw)
    }

    private var accentPreset: AccentPreset {
        ThemeSettings.accent(from: accentId)
    }

    var body: some View {
        content
            .animation(.default, value: model.phase)
            .preferredColorScheme(ThemeSettings.colorScheme(for: themeMode))
            .tint(FreeSklTheme.color(for: accentPreset))
            .onChange(of: scenePhase) { _, newPhase in
                guard newPhase == .active, model.phase == .ready else { return }
                Task { await model.refresh() }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loggedOut:
            LoginView(
                initialLogin: model.lastLogin,
                notice: model.loginNotice,
                onParentLogin: { login, password, remember in
                    await model.loginParent(
                        login: login,
                        password: password,
                        remember: remember
                    )
                },
                onRememberDisabled: {
                    model.clearSavedCredentials()
                },
                onWebLogin: { session in
                    Task { @MainActor in
                        model.login(session)
                    }
                }
            )
        case .loading:
            ProgressView("Загрузка…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ContentUnavailableView {
                Label("Нет данных", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("Повторить") {
                    Task { await model.bootstrap() }
                }
                Button("Выйти", role: .destructive) {
                    model.logout()
                }
            }
        case .ready:
            MainTabView(model: model)
        }
    }
}

private enum Tab: Hashable {
    case diary
    case grades
    case settings
}

private struct MainTabView: View {
    let model: AppModel
    @State private var selection = Tab.diary

    var body: some View {
        TabView(selection: $selection) {
            NavigationStack {
                DiaryView(model: model)
            }
            .tabItem { Label("Дневник", systemImage: "book") }
            .tag(Tab.diary)

            NavigationStack {
                GradesView(model: model)
            }
            .tabItem { Label("Оценки", systemImage: "chart.bar") }
            .tag(Tab.grades)

            NavigationStack {
                SettingsView(model: model)
            }
            .tabItem { Label("Настройки", systemImage: "gearshape") }
            .tag(Tab.settings)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if model.isShowingCachedData {
                CachedDataBanner(updatedAt: model.cacheUpdatedAt)
            }
        }
    }
}

private struct CachedDataBanner: View {
    let updatedAt: Date?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.exclamationmark")
            if let updatedAt {
                Text("Показаны сохранённые данные на \(updatedAt, format: .dateTime.day().month().year().hour().minute())")
            } else {
                Text("Показаны сохранённые данные")
            }
            Spacer(minLength: 0)
        }
        .font(.footnote)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.yellow.opacity(0.2))
    }
}

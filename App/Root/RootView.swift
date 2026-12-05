import SwiftUI
import FreeSklCore

struct RootView: View {
    let model: AppModel

    var body: some View {
        content
            .animation(.default, value: model.phase)
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loggedOut:
            LoginView { session in
                Task { @MainActor in
                    model.login(session)
                }
            }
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
    case schedule
    case grades
    case settings
}

private struct MainTabView: View {
    let model: AppModel
    @State private var selection = Tab.diary

    var body: some View {
        TabView(selection: $selection) {
            PlaceholderScreen(
                title: "Дневник",
                systemImage: "book",
                detail: diaryDetail
            )
            .tabItem { Label("Дневник", systemImage: "book") }
            .tag(Tab.diary)

            PlaceholderScreen(
                title: "Расписание",
                systemImage: "calendar",
                detail: "Расписание появится позже."
            )
            .tabItem { Label("Расписание", systemImage: "calendar") }
            .tag(Tab.schedule)

            PlaceholderScreen(
                title: "Оценки",
                systemImage: "chart.bar",
                detail: gradesDetail
            )
            .tabItem { Label("Оценки", systemImage: "chart.bar") }
            .tag(Tab.grades)

            SettingsPlaceholder(model: model)
                .tabItem { Label("Настройки", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if model.isShowingCachedData {
                CachedDataBanner(updatedAt: model.cacheUpdatedAt)
            }
        }
    }

    private var diaryDetail: String {
        model.weekDays.isEmpty
            ? "Данные дневника появятся позже."
            : "Загружено дней: \(model.weekDays.count)."
    }

    private var gradesDetail: String {
        model.summary.isEmpty
            ? "Аналитика по предметам появится позже."
            : "Предметов в аналитике: \(model.summary.count)."
    }
}

private struct PlaceholderScreen: View {
    let title: String
    let systemImage: String
    let detail: String

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: systemImage)
                    .font(.system(size: 48))
                    .foregroundStyle(.tint)
                Text(title)
                    .font(.title2.bold())
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(title)
        }
    }
}

private struct SettingsPlaceholder: View {
    let model: AppModel

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Выйти", role: .destructive) {
                        model.logout()
                    }
                } footer: {
                    Text("Экран настроек появится позже.")
                }
            }
            .navigationTitle("Настройки")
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

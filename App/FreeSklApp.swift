import SwiftUI
import FreeSklCore

@main
struct FreeSklApp: App {
    private let tokenStore = KeychainTokenStore()

    @State private var session: AuthSession?
    @State private var errorMessage: String?

    var body: some Scene {
        WindowGroup {
            if let session {
                SignedInPlaceholderView(session: session)
            } else {
                LoginView { newSession in
                    do {
                        try tokenStore.save(newSession)
                        session = newSession
                    } catch {
                        errorMessage = "Не удалось сохранить сессию. Попробуйте войти ещё раз."
                    }
                }
                .alert(
                    "Ошибка входа",
                    isPresented: Binding(
                        get: { errorMessage != nil },
                        set: { if !$0 { errorMessage = nil } }
                    )
                ) {
                    Button("OK", role: .cancel) { errorMessage = nil }
                } message: {
                    Text(errorMessage ?? "")
                }
            }
        }
    }
}

private struct SignedInPlaceholderView: View {
    let session: AuthSession

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(.green)

            Text("Вы вошли")
                .font(.title2.bold())

            Text("Вход выполнен. Данные дневника появятся позже.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}

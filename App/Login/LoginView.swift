import SwiftUI
import FreeSklCore

struct LoginView: View {
    let onLoggedIn: (AuthSession) -> Void

    @State private var isShowingWebLogin = false

    var body: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "books.vertical.fill")
                .font(.system(size: 56))
                .foregroundStyle(.tint)

            Text("FreeSkl")
                .font(.largeTitle.bold())

            Text("Дневник e-schools.by")
                .font(.headline)
                .foregroundStyle(.secondary)

            Text("Войдите в аккаунт ученика или родителя")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                isShowingWebLogin = true
            } label: {
                Text("Войти")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 32)
            .padding(.top, 8)

            Spacer()
        }
        .padding()
        .sheet(isPresented: $isShowingWebLogin) {
            NavigationStack {
                WebLoginView { session in
                    isShowingWebLogin = false
                    onLoggedIn(session)
                }
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("Вход")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Отмена") {
                            isShowingWebLogin = false
                        }
                    }
                }
            }
        }
    }
}

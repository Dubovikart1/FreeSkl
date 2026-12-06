import SwiftUI
import FreeSklCore

struct LoginView: View {
    let initialLogin: String
    let notice: String?
    let onParentLogin: (String, String, Bool) async -> String?
    let onRememberDisabled: () -> Void
    let onWebLogin: (AuthSession) -> Void

    @AppStorage(RememberLoginStorage.defaultsKey) private var remember = true

    @State private var login = ""
    @State private var password = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var isShowingWebLogin = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case login
        case password
    }

    private var trimmedLogin: String {
        login.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSubmitDisabled: Bool {
        trimmedLogin.isEmpty || password.isEmpty || isSubmitting
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header
                parentForm
                divider
                webSection
            }
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.vertical, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            if login.isEmpty {
                login = initialLogin
            }
        }
        .onChange(of: remember) { _, isEnabled in
            if !isEnabled {
                onRememberDisabled()
            }
        }
        .sheet(isPresented: $isShowingWebLogin) {
            NavigationStack {
                WebLoginView { session in
                    isShowingWebLogin = false
                    onWebLogin(session)
                }
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("Вход через сайт")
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

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 56))
                .foregroundStyle(.tint)

            Text("FreeSkl")
                .font(.largeTitle.bold())

            Text("Дневник e-schools.by")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
    }

    private var parentForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Вход для родителей")
                .font(.headline)

            if let notice, errorMessage == nil {
                Text(notice)
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            TextField("Логин", text: $login)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textContentType(.username)
                .focused($focusedField, equals: .login)
                .submitLabel(.next)
                .onSubmit {
                    focusedField = .password
                }
                .textFieldStyle(.roundedBorder)

            SecureField("Пароль", text: $password)
                .textContentType(.password)
                .focused($focusedField, equals: .password)
                .submitLabel(.go)
                .onSubmit {
                    submit()
                }
                .textFieldStyle(.roundedBorder)

            Toggle("Запомнить меня", isOn: $remember)
                .disabled(isSubmitting)

            Text(
                remember
                    ? "Логин и пароль сохранятся в Keychain на этом устройстве"
                    : "Пароль не сохраняется"
            )
            .font(.footnote)
            .foregroundStyle(.secondary)

            Button {
                submit()
            } label: {
                HStack(spacing: 8) {
                    if isSubmitting {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Text("Войти")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isSubmitDisabled)

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.secondary.opacity(0.08))
        )
    }

    private var divider: some View {
        HStack(spacing: 12) {
            Rectangle()
                .fill(Color.secondary.opacity(0.25))
                .frame(height: 1)
            Text("или")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Rectangle()
                .fill(Color.secondary.opacity(0.25))
                .frame(height: 1)
        }
    }

    private var webSection: some View {
        VStack(spacing: 8) {
            Button {
                isShowingWebLogin = true
            } label: {
                Text("Войти через сайт")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.bordered)
            .disabled(isSubmitting)

            Text("Для аккаунта ученика")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func submit() {
        guard !isSubmitting else { return }

        guard !trimmedLogin.isEmpty else {
            errorMessage = "Введите логин."
            focusedField = .login
            return
        }

        guard !password.isEmpty else {
            errorMessage = "Введите пароль."
            focusedField = .password
            return
        }

        errorMessage = nil
        focusedField = nil
        isSubmitting = true

        Task { @MainActor in
            let message = await onParentLogin(trimmedLogin, password, remember)
            if let message {
                errorMessage = message
                focusedField = .password
            }
            isSubmitting = false
        }
    }
}

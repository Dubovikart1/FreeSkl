# Нативный вход: план реализации

> **For agentic workers:** REQUIRED SUB-SKILL: Use subagent-driven-development (recommended) or executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Добавить нативную форму входа для родителя, сохранять логин/пароль в Keychain по согласию и тихо входить при запуске, сохранив веб-вход для ученика.

**Architecture:** `AppModel` получает `CredentialStore` и при запуске сначала восстанавливает сессию по токену, затем — сохранёнными родительскими данными. `LoginView` получает начальный логин, уведомление и два замыкания: нативный вход родителя и веб-вход. Токены и пароль хранятся только в Keychain; веб-вход и выход очищают сохранённые данные.

**Tech Stack:** Swift 6, SwiftUI, Security (Keychain), WebKit, Foundation. Без новых зависимостей.

**Spec:** `docs/superpowers/specs/2026-12-06-native-login-design.md`

## Global Constraints

- Минимальная iOS — 18.0; `TARGETED_DEVICE_FAMILY` и ориентации не менять.
- `FreeSklCore` остаётся Foundation-only; тесты Core гоняются на Linux.
- App-слой не имеет unit-тестов на Linux: проверка — `swiftc -frontend -parse`, CI-сборка на macOS и ручные проверки.
- Пароль и токены никогда не логируются, не пишутся в UserDefaults и не попадают в кэш данных.
- `ParentCredentials` — только Keychain, service/account `by.freeskl.parent-credentials`, accessibility `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.
- `lastLogin` — UserDefaults-ключ `freeskl.lastLogin`; `rememberLogin` — `freeskl.rememberLogin`, по умолчанию `true`.
- Веб-вход для ученика сохраняется; нативного входа ученика нет.
- Не коммитить и не пушить без явной просьбы пользователя. Если просьбы нет — оставить рабочее дерево для проверки.

## Review Focus

- Неверный сохранённый пароль не должен повторяться при каждом запуске: пароль очищается, логин остаётся, показывается сообщение.
- Сетевой сбой при авто-входе не должен удалять сохранённые данные: экран ошибки с «Повторить».
- Веб-вход должен очищать сохранённые родительские данные, чтобы не войти старым аккаунтом.
- «Запомнить меня» выключено — после успешного входа сохранённых данных быть не должно.
- Выход должен очищать токен и сохранённые данные; следующий запуск показывает форму.
- Ученик после веб-входа должен автоматически восстанавливать сессию по токену.

---

### Task 1: Keychain-хранилище родительских данных

**Files:**
- Create: `App/Persistence/KeychainCredentialStore.swift`

**Interfaces:**
- Produces:
  - `struct ParentCredentials: Codable, Sendable, Equatable { var login: String; var password: String }`
  - `protocol CredentialStore: Sendable { func load() throws -> ParentCredentials?; func save(_ credentials: ParentCredentials) throws; func clear() throws }`
  - `struct KeychainCredentialStore: CredentialStore`

- [ ] **Step 0: Создать ветку**

Run: `git switch -c feat/native-login`
Expected: switched to a new branch from `feat/logo-v2`.

- [ ] **Step 1: Создать `KeychainCredentialStore.swift`**

Повторить структуру `App/Persistence/KeychainTokenStore.swift`:
- `load()`: `SecItemCopyMatching` с `kSecReturnData`, `kSecMatchLimitOne`;
  `errSecItemNotFound` → `nil`; успех → JSON-декодирование `ParentCredentials`;
  остальное → `KeychainError.status`.
- `save(_:)`: JSON-кодирование, `SecItemDelete` старого элемента,
  `SecItemAdd` с `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`; ошибка →
  `KeychainError.status`.
- `clear()`: `SecItemDelete`; `errSecSuccess` и `errSecItemNotFound` считать успехом.
- service и account — оба `by.freeskl.parent-credentials`.
- `KeychainError` уже объявлен в `KeychainTokenStore.swift`; использовать его.

- [ ] **Step 2: Проверить синтаксис**

Run: `swiftc -frontend -parse App/Persistence/KeychainCredentialStore.swift`
Expected: exit 0, без ошибок.

- [ ] **Step 3: Commit (только если пользователь явно разрешил)**

```bash
git add App/Persistence/KeychainCredentialStore.swift
git commit -m "feat(app): add parent credential store"
```

---

### Task 2: Авто-вход по сохранённым данным в `AppModel`

**Files:**
- Modify: `App/AppModel.swift`

**Interfaces:**
- Consumes: `CredentialStore`, `ParentCredentials` из Task 1.
- Produces:
  - `private let credentialStore: CredentialStore`
  - `private(set) var lastLogin: String`
  - `private(set) var loginNotice: String?`
  - `private var isBootstrapping = false`
  - `private enum SessionRestoreResult { case started, unauthorized, failed }`
  - `private func restoreSession(_ stored: AuthSession, allowRefresh: Bool) async -> SessionRestoreResult`
  - `private func signInWithSavedCredentials() async -> Bool`
  - `private func isBadCredentials(_ error: Error) -> Bool`

- [ ] **Step 1: Добавить константу и свойства**

В начале файла рядом с `ActiveChildStorage`:

```swift
enum LastLoginStorage {
    static let defaultsKey = "freeskl.lastLogin"
}
```

В `AppModel`:
- `phase` инициализировать `.loading` вместо `.loggedOut`.
- Добавить `credentialStore`, `lastLogin`, `loginNotice`, `isBootstrapping`.
- В `init` добавить параметр `credentialStore: CredentialStore = KeychainCredentialStore()`.
- `lastLogin` инициализировать при объявлении свойства из
  `UserDefaults.standard.string(forKey: LastLoginStorage.defaultsKey) ?? ""`.
  Не присваивать его в `nonisolated init`: `@Observable` делает сеттер
  main-actor-isolated, и Swift 6 отклоняет такую запись.

- [ ] **Step 2: Переписать `bootstrap()`**

Порядок:
1. `guard !isBootstrapping else { return }`; выставить флаг и `defer`.
2. `phase = .loading`; `loginNotice = nil`; `clearData()`.
3. Если `try? tokenStore.load()` вернул сессию — `restoreSession(stored, allowRefresh: true)`.
   - `.started` и `.failed` → return.
   - `.unauthorized` → продолжить к шагу 4.
4. `if await signInWithSavedCredentials() { return }`.
5. Если `phase` уже `.failed` — return. Иначе `phase = .loggedOut`.

- [ ] **Step 3: Добавить `restoreSession`**

Поведение:
- `session = stored`; создать `client = makeClient()` и сохранить в `self.client`.
- При `allowRefresh` вызвать `client.refreshIfNeeded()`; при `unauthorized` —
  `invalidateSession()` и вернуть `.unauthorized`; прочие ошибки refresh
  игнорировать и продолжить с текущим токеном.
- `fetch(key: "me", network: { try await client.me() })`:
  - `nil` и `isLoggedOut` → `.unauthorized`;
  - `nil` иначе → `phase = .failed("Нет связи и нет сохранённых данных.")`, `.failed`;
- `apply(me)`; если `schoolId`/`studentId` пусты — `.failed` с текущим текстом
  «Не удалось определить ученика. Войдите снова.».
- `loadStudentScopedData(keepWeekDaysOnFailure: true)`; если `isLoggedOut` → `.unauthorized`.
- `phase = .ready`; `scheduleGradesLoad()`; `loginNotice = nil`; `.started`.

- [ ] **Step 4: Добавить `signInWithSavedCredentials`**

Поведение:
- `credentialStore.load()`; если данных нет/пустые login или password → `false`.
- `lastLogin = credentials.login`; записать `lastLogin` в UserDefaults.
- `makeClient().loginParent(login:password:)`; при успехе сохранить `client` и `session`.
- Вызвать `restoreSession(session, allowRefresh: false)`:
  - `.started`/`.failed` → `true`;
  - `.unauthorized` → очистить credentials, `loginNotice = "Не удалось войти автоматически. Войдите снова."`, `false`.
- В `catch`:
  - `isBadCredentials(error)` или `isUnauthorized(error)` → `credentialStore.clear()`,
    `loginNotice = "Сохранённый пароль больше не подходит. Введите пароль заново."`, `false`;
  - иначе → `phase = .failed("Не удалось войти автоматически. Проверьте соединение.")`, `false`.
- `isBadCredentials`: `ESchoolAPIError.unauthorized` или `badResponse` с кодом
  `400`, `401`, `403`, `422`.

- [ ] **Step 5: Обновить `invalidateSession()`**

После очистки токена/кэша/данных и до `phase = .loggedOut`:
```swift
if loginNotice == nil {
    loginNotice = "Сессия истекла. Войдите снова."
}
```
Сохранённые credentials не очищать: они могут быть валидны и будут проверены
при следующем запуске (или очищены после неудачной попытки).

- [ ] **Step 6: Проверить синтаксис**

Run: `swiftc -frontend -parse App/AppModel.swift`
Expected: exit 0.

- [ ] **Step 7: Commit (только если пользователь явно разрешил)**

```bash
git add App/AppModel.swift
git commit -m "feat(app): restore session with saved parent credentials"
```

---

### Task 3: Нативный вход и очистка данных

**Files:**
- Modify: `App/AppModel.swift`

**Interfaces:**
- Consumes: `credentialStore`, `ParentCredentials`, `lastLogin`, `loginNotice`, `bootstrap()` из Task 2.
- Produces:
  - `func loginParent(login: String, password: String, remember: Bool) async -> String?`
  - `private func loginErrorMessage(for error: Error) -> String`

- [ ] **Step 1: Добавить `loginParent`**

Сигнатура: `func loginParent(login: String, password: String, remember: Bool) async -> String?`

Поведение:
1. `login = login.trimmingCharacters(in: .whitespacesAndNewlines)`.
   Пустой логин → `"Введите логин."`; пустой пароль → `"Введите пароль."`.
2. `loginNotice = nil`.
3. `makeClient().loginParent(login:password:)`; при успехе:
   - сохранить `client`, `session`, `lastLogin = login`;
   - если `remember`: `credentialStore.save(ParentCredentials(login:password:))`
     и записать `lastLogin` в UserDefaults;
   - иначе: `credentialStore.clear()` и удалить `lastLogin` из UserDefaults,
     `lastLogin = ""`;
   - `clearCache()`; `await bootstrap()`; вернуть `nil`.
4. При ошибке вернуть `loginErrorMessage(for: error)`.
5. Ошибки сохранения credentials не должны отменять уже успешный вход;
   использовать `try?`.

- [ ] **Step 2: Добавить `loginErrorMessage`**

Маппинг:
- `.unauthorized` и `badResponse(400/401/403/422)` →
  `"Неверный логин или пароль. Для аккаунта ученика используйте вход через сайт."`
- `badResponse(429)` → `"Слишком много попыток. Подождите немного и попробуйте снова."`
- прочие `badResponse` → `"Сервер временно недоступен. Попробуйте ещё раз."`
- `.timedOut` → `"Сервер не ответил. Проверьте соединение и попробуйте снова."`
- `.invalidResponse`/`DecodingError` → `"Не удалось войти. Попробуйте ещё раз."`
- остальное → `"Нет связи. Проверьте соединение и попробуйте снова."`

- [ ] **Step 3: Обновить веб-вход `login(_:)`**

Перед сохранением новой сессии:
- `try? credentialStore.clear()`;
- `lastLogin = ""`; удалить `lastLogin` из UserDefaults;
- `loginNotice = nil`;
- `phase = .loading` перед запуском `Task { await bootstrap() }`.

Существующую обработку ошибки сохранения токена и `clearCache()` сохранить.

- [ ] **Step 4: Обновить `logout()`**

Добавить:
- `try? credentialStore.clear()`;
- `lastLogin = ""`; удалить ключ `freeskl.lastLogin`;
- `loginNotice = nil`.
Остальную очистку (токен, кэш, данные, activeChild) сохранить.

- [ ] **Step 5: Проверить синтаксис**

Run: `swiftc -frontend -parse App/AppModel.swift`
Expected: exit 0.

- [ ] **Step 6: Commit (только если пользователь явно разрешил)**

```bash
git add App/AppModel.swift
git commit -m "feat(app): add native parent login and credential cleanup"
```

---

### Task 4: Экран входа

**Files:**
- Modify: `App/Login/LoginView.swift`

**Interfaces:**
- Consumes: `AuthSession` из `FreeSklCore`.
- Produces:
  ```swift
  struct LoginView: View {
      let initialLogin: String
      let notice: String?
      let onParentLogin: (String, String, Bool) async -> String?
      let onWebLogin: (AuthSession) -> Void
  }
  ```

- [ ] **Step 1: Переписать `LoginView`**

Обязательные элементы:
- Заголовок `FreeSkl`, подзаголовок `Дневник e-schools.by`,
  иконка `books.vertical.fill` (как сейчас).
- Секция `Вход для родителей`.
- `TextField("Логин")`: `.textInputAutocapitalization(.never)`,
  `.autocorrectionDisabled()`, `.textContentType(.username)`.
- `SecureField("Пароль")`: `.textContentType(.password)`.
- `Toggle("Запомнить меня", isOn: $remember)` с `@AppStorage("freeskl.rememberLogin")`,
  значение по умолчанию `true`.
- Подпись: при включённом toggle — «Логин и пароль сохранятся в Keychain
  на этом устройстве», при выключенном — «Пароль не сохраняется».
- Кнопка «Войти» с `ProgressView` во время запроса; disabled при пустых полях
  (логин после trim) или во время запроса.
- Разделитель с текстом «или».
- Кнопка «Войти через сайт»; подпись «Для аккаунта ученика».
- `notice` показывать над формой; локальную ошибку — под формой.
  Локальная ошибка имеет приоритет над `notice`.
- При появлении: `login = initialLogin`, если поле пустое.
- `@FocusState`: логин → пароль → отправка; `.submitLabel(.next/.go)`.
- Состояния: `login`, `password`, `isSubmitting`, `errorMessage`,
  `isShowingWebLogin`.
- Сабмит: очистить `errorMessage`, `isSubmitting = true`,
  `await onParentLogin(login, password, remember)`; при ошибке показать её,
  вернуть фокус на пароль, `isSubmitting = false`.
- Веб-лист: текущий `WebLoginView` в `NavigationStack`; при успехе закрыть лист
  и вызвать `onWebLogin(session)`; заголовок «Вход через сайт».
- Ошибка/уведомление не очищают введённые поля.

- [ ] **Step 2: Проверить синтаксис**

Run: `swiftc -frontend -parse App/Login/LoginView.swift`
Expected: exit 0.

- [ ] **Step 3: Commit (только если пользователь явно разрешил)**

```bash
git add App/Login/LoginView.swift
git commit -m "feat(app): add native parent login form"
```

---

### Task 5: Связать `RootView` и обновить README

**Files:**
- Modify: `App/Root/RootView.swift`
- Modify: `README.md`
- Modify: `docs/superpowers/specs/2026-12-06-native-login-design.md` (статус: утверждён)

**Interfaces:**
- Consumes: `LoginView(initialLogin:notice:onParentLogin:onWebLogin:)` из Task 4,
  `AppModel.loginParent`, `AppModel.login`, `AppModel.lastLogin`, `AppModel.loginNotice`.

- [ ] **Step 1: Обновить `RootView`**

В `.loggedOut`:
```swift
LoginView(
    initialLogin: model.lastLogin,
    notice: model.loginNotice,
    onParentLogin: { login, password, remember in
        await model.loginParent(login: login, password: password, remember: remember)
    },
    onWebLogin: { session in
        Task { @MainActor in
            model.login(session)
        }
    }
)
```

- [ ] **Step 2: Обновить README**

- В описании входа: нативная форма для родителя, опциональное сохранение
  логина/пароля в Keychain; для ученика — веб-форма.
- Добавить в возможности: «Вход родителя по логину/паролю; авто-вход при запуске».
- Добавить в безопасность: пароль хранится только в Keychain, очищается при
  выходе и веб-входе; токены — как раньше.
- Не обещать нативный вход ученика.

- [ ] **Step 3: Проверить синтаксис**

Run:
```bash
swiftc -frontend -parse App/Root/RootView.swift App/Login/LoginView.swift App/AppModel.swift App/Persistence/KeychainCredentialStore.swift
```
Expected: exit 0.

- [ ] **Step 4: Commit (только если пользователь явно разрешил)**

```bash
git add App/Root/RootView.swift README.md docs/superpowers/specs/2026-12-06-native-login-design.md
git commit -m "feat(app): wire native login screen and document auth"
```

---

### Task 6: Проверка

**Files:**
- No new files.

- [ ] **Step 1: Прогнать Core-тесты**

Run: `swift test --package-path Core`
Expected: все тесты PASS (сейчас 68).

- [ ] **Step 2: Проверить синтаксис всех изменённых App-файлов**

Run:
```bash
swiftc -frontend -parse App/AppModel.swift App/Login/LoginView.swift App/Root/RootView.swift App/Persistence/KeychainCredentialStore.swift
```
Expected: exit 0.

- [ ] **Step 3: CI-сборка (только после разрешённого коммита/пуша)**

Run:
```bash
git push -u origin feat/native-login
RUN_ID=$(gh run list --repo Dubovikart1/FreeSkl --workflow ios.yml --branch feat/native-login --limit 1 --json databaseId --jq '.[0].databaseId')
gh run watch --repo Dubovikart1/FreeSkl "$RUN_ID"
```
Expected: workflow `ios` зелёный, IPA собран. Если пользователь не разрешил
коммит/пуш — зафиксировать, что CI не запускался.

- [ ] **Step 4: Ручные проверки на устройстве**

- Неверный пароль родителя → сообщение, поля не очищаются, токен не сохранён.
- Верный пароль родителя + «Запомнить меня» → приложение открывается,
  вкладки работают; повторный запуск не показывает веб-форму.
- Выход → очищены сохранённые данные; повторный запуск показывает форму,
  логин не подставлен.
- Вход ученика через «Войти через сайт» → приложение открывается; повторный
  запуск восстанавливает сессию по токену.
- «Запомнить меня» выключено + верный пароль → вход работает; после выхода
  и повторного запуска сохранённых данных нет.
- Включить авиарежим, нажать «Войти» → понятная ошибка сети, без падения.
- iPad: форма не обрезается, клавиатура не перекрывает поля.

- [ ] **Step 5: Self-review**

Сверить дифф с Review Focus: каждый пункт либо проверен вручную, либо
явно помечен как проверяемый только код-ревью:
- неверный сохранённый пароль и повторный запуск;
- сетевой сбой при авто-входе;
- очистка родительских данных при веб-входе.
Убедиться, что пароль/токены нигде не логируются и не попадают
в UserDefaults.

- [ ] **Step 6: Финальный коммит (только если пользователь явно разрешил)**

```bash
git add App README.md docs/superpowers
git commit -m "feat(app): native parent login with saved credentials"
```

---

## Review addendum (2026-12-06)

Уточнения после независимого ревью, заменяют соответствующие шаги выше:

1. `lastLogin` инициализируется при объявлении свойства, а не в
   `nonisolated init` (см. Task 2 Step 1).
2. Выключение «Запомнить меня» немедленно вызывает
   `AppModel.clearSavedCredentials()` через новый колбэк
   `LoginView.onRememberDisabled`.
3. `signInWithSavedCredentials()` требует, чтобы `freeskl.rememberLogin`
   не был `false`; иначе сохранённые данные очищаются и авто-вход по паролю
   не выполняется. Токен-авто-вход от тумблера не зависит.
4. Пока нативный вход выполняется, тумблер и кнопка «Войти через сайт»
   заблокированы, чтобы веб-вход и нативный вход не шли одновременно.
5. README уточняет: авто-вход по сессии не зависит от тумблера, по паролю —
   зависит.
6. После `401` при восстановлении токена `bootstrap()` возвращает
   `phase = .loading` перед `signInWithSavedCredentials()`, чтобы во время
   тихого входа не показывать интерактивную форму и не допускать
   параллельный ручной или веб-вход.

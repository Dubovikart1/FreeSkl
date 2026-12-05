# FreeSkl

FreeSkl — неофициальный клиент дневника [e-schools.by](https://e-schools.by) для iPhone. Вход через обычную веб-форму школы, токены хранятся в Keychain, без телеметрии и сторонних сервисов.

> **FreeSkl — неофициальный клиент, не связан с ГАИЦ/Минобразования.**

## Возможности

- Вход аккаунтом ученика или родителя через веб-форму e-schools.by; сессия в Keychain.
- Дневник по неделям с отметками; переключение недель.
- Расписание на неделю с подсветкой текущего урока.
- Оценки: средний балл, цель, итоговые оценки и аналитика по предмету.
- Темы оформления (светлая, тёмная, системная) и акцентные цвета.
- Офлайн-кэш: при отсутствии сети показываются сохранённые данные с баннером.

## Требования

- iPhone с **iOS 18.0** или новее.
- **Бесплатный Apple ID** для подписи приложения — сборка из CI не подписана.
- Компьютер (Linux/Windows/macOS) только для первичной установки SideStore. Mac для сборки не нужен.

## Сборка и установка

Сборка выполняется в CI (`.github/workflows/ios.yml`):

- **core-tests** — `swift test` для пакета `FreeSklCore` на Ubuntu.
- **build-ipa** — неразмеченная сборка (`xcodebuild`, `CODE_SIGNING_ALLOWED=NO`) и упаковка в `FreeSkl.ipa` на macOS.

Скачать `.ipa`: вкладка **Actions** → workflow **iOS** → последний успешный запуск → артефакт **`FreeSkl-ipa`**. Артефакт не подписан и устанавливается через SideStore с вашим Apple ID.

Подробная инструкция для Linux: **[docs/install-sidestore.md](docs/install-sidestore.md)** — pairing-файл (`jitterbugpair`/AltServer-Linux), SideStore, подпись бесплатным Apple ID, установка и переподпись каждые 7 дней.

## Технологии

- Swift 6, SwiftUI, Observation.
- `FreeSklCore` — SwiftPM-пакет с API-клиентом, моделями, аналитикой, кэшем и темами; XCTest.
- XcodeGen (`project.yml`), GitHub Actions.
- Bundle ID: `by.freeskl.app`. Минимальная версия iOS: 18.0.

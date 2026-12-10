# Щоденник велосипедиста

Flutter-застосунок для macOS: обліковий запис, велосипеди, поїздки, обслуговування та фотографії. Firebase Authentication відповідає за вхід, Cloud Firestore — за записи, Supabase Storage — за приватні фото. Локальний кеш і черга підтримують роботу із записами без мережі.

## Запуск dev / prod (ЛР7)

Потрібні Flutter 3.47.4 та Xcode з підтримкою Swift Package Manager.

```sh
flutter pub get
flutter run -d macos --dart-define-from-file=config/dev.json
flutter run -d macos --dart-define-from-file=config/prod.json
```

Перед другим запуском зупиніть перший. У VS Code ці команди доступні як `macOS — dev` і `macOS — prod` у Run and Debug.

| Параметр | dev | prod |
| --- | --- | --- |
| APP_ENV | dev | prod |
| APP_NAME | Щоденник велосипедиста DEV | Щоденник велосипедиста |
| ENABLE_LOGGING | true | false |

У dev видно помаранчеву позначку DEV. У prod її немає. Конфігурація компілюється в застосунок: для перемикання потрібен новий запуск, hot reload недостатньо. Середовище dev/prod і режим debug/release — незалежні поняття. Без параметрів обирається dev.

Обидва середовища використовують той самий Firebase-проєкт і Supabase Storage. Це не ізольовані бази: тестові записи зберігаються в тому самому акаунті. JSON-конфігурації містять лише відкриті параметри; dart-define не є сховищем секретів.

## Перевірка

```sh
flutter analyze
flutter test --dart-define-from-file=config/dev.json
flutter test --dart-define-from-file=config/prod.json
```

## GitHub Actions

`.github/workflows/macos.yml` запускається після push у main, pull request до main або вручну. Автоматичний запуск збирає prod; вручну можна вибрати dev або prod.

Послідовність: checkout → Flutter → залежності → analyze → тести dev і prod → release-збірка macOS → ZIP-артефакт.

На вкладці Actions відкрийте успішний запуск `macOS CI`, унизу в Artifacts завантажте `cyclist_diary-macos-prod` (або dev). Артефакти зберігаються 14 днів.

CI використовує `scripts/build_ci_macos.sh`. Артефакт не підписаний сертифікатом Apple і не нотаризований: це результат навчальної автоматичної збірки, а не готовий інсталятор для публічного поширення. Для звичного локального запуску використовуйте команди вище та власну команду підписування в Xcode. У CI пропускається лише завантаження символів Crashlytics; локальне налаштування підпису не змінюється.

## Основні файли

- `lib/main.dart` — запуск Firebase, провайдери стану, тема й навігація після входу.
- `lib/core/config/app_config.dart` — читання і перевірка параметрів середовища.
- `lib/features/auth/` — автентифікація.
- `lib/features/diary/data/` — моделі, Firestore-репозиторій, офлайн-кеш і черга.
- `lib/features/diary/state/diary_state.dart` — стан і операції щоденника.
- `lib/core/media/` — фотографії та очищення невикористаних файлів.
- `firestore.rules`, `supabase/storage_policies.sql` — правила доступу до даних і фото.

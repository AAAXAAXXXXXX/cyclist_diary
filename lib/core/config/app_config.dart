/// Параметри збірки: передаються через --dart-define-from-file.
/// Конфігурація середовища не залежить від режиму debug/release.
abstract final class AppConfig {
  static const environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'dev',
  );
  static const appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'Щоденник велосипедиста DEV',
  );
  static const enableLogging = bool.fromEnvironment(
    'ENABLE_LOGGING',
    defaultValue: true,
  );
  static bool get isDev => environment == 'dev';

  static void validate() {
    if (environment != 'dev' && environment != 'prod') {
      throw StateError('APP_ENV має бути dev або prod');
    }
    if (appName.trim().isEmpty) {
      throw StateError('APP_NAME не може бути порожнім');
    }
  }
}

/// Параметри збірки: передаються через --dart-define-from-file.
/// Конфігурація середовища не залежить від режиму debug/release.
abstract final class AppConfig {
  static const environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'dev',
  );
  static const enableLogging = bool.fromEnvironment(
    'ENABLE_LOGGING',
    defaultValue: true,
  );

  static void validate() {
    if (environment != 'dev' && environment != 'prod') {
      throw StateError('APP_ENV має бути dev або prod');
    }
  }
}

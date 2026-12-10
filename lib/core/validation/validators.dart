class Validators {
  static String? requiredText(String? value) =>
      value == null || value.trim().isEmpty ? 'Заповніть це поле' : null;

  static String? email(String? value) {
    if (requiredText(value) != null) return 'Введіть електронну пошту';
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value!.trim())
        ? null
        : 'Введіть коректну електронну пошту';
  }

  static String? password(String? value) => (value?.length ?? 0) < 6
      ? 'Пароль має містити щонайменше 6 символів'
      : null;

  static String? httpsUrl(String? value) {
    final uri = Uri.tryParse(value?.trim() ?? '');
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? null
        : 'Введіть HTTPS-посилання на зображення';
  }
}

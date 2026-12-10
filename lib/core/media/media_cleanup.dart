import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'media_repository.dart';

abstract interface class MediaCleanupStore {
  Future<List<String>?> getStringList(String key);
  Future<void> setStringList(String key, List<String> value);
  Future<String?> getString(String key);
}

class PreferencesMediaCleanupStore implements MediaCleanupStore {
  final preferences = SharedPreferencesAsync();
  @override
  Future<List<String>?> getStringList(String key) =>
      preferences.getStringList(key);
  @override
  Future<void> setStringList(String key, List<String> value) =>
      preferences.setStringList(key, value);
  @override
  Future<String?> getString(String key) => preferences.getString(key);
}

/// Перевіряємо посилання на сервері та в локальній черзі перед DELETE.
/// При помилці читання нічого не видаляємо, повторюємо пізніше.
class MediaCleanup {
  MediaCleanup(
    this.repository,
    this.references, {
    MediaCleanupStore? preferences,
  }) : _preferences = preferences ?? PreferencesMediaCleanupStore() {
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(run()),
    );
    unawaited(run());
  }
  final MediaRepository repository;
  final Future<Set<String>> Function() references;
  final MediaCleanupStore _preferences;
  final Set<String> _held = {};
  late final Timer _timer;
  Future<void> _serial = Future.value();
  bool _disposed = false;
  String? error;
  String get _key => 'media_cleanup_v1_${repository.uid}';
  Future<void> _locked(Future<void> Function() action) {
    final next = _serial.then((_) => action());
    _serial = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  Future<void> track(Iterable<String> urls, {bool hold = false}) =>
      _locked(() async {
        final own = urls.where(repository.owns).toSet();
        final saved = (await _preferences.getStringList(_key) ?? []).toSet();
        saved.addAll(own);
        await _preferences.setStringList(_key, saved.toList());
        if (hold) _held.addAll(own);
      });
  void release(Iterable<String> urls) {
    _held.removeAll(urls);
    unawaited(run());
  }

  Future<void> run() => _locked(() async {
    if (_disposed) return;
    try {
      final saved = (await _preferences.getStringList(_key) ?? []).toSet();
      if (saved.isEmpty) return;
      final used = await references(); // тільки серверні, не кешовані дані
      final local = await _preferences.getString('diary_v1_${repository.uid}');
      void collect(dynamic value) {
        if (value is String) {
          used.add(value);
        }
        if (value is List) {
          for (final v in value) {
            collect(v);
          }
        }
        if (value is Map) {
          for (final v in value.values) {
            collect(v);
          }
        }
      }

      // Старий кеш також захищає фото: зайвий файл краще за втрату даних.
      if (local != null) collect(jsonDecode(local));
      for (final url in saved.toList()) {
        if (_disposed) return;
        if (_held.contains(url) || used.contains(url)) continue;
        await repository.delete(url);
        saved.remove(url);
        await _preferences.setStringList(_key, saved.toList());
      }
      error = null;
    } catch (_) {
      error = 'Очищення невикористаних фото буде повторено після відновлення зв’язку.';
    }
  });
  void dispose() {
    _disposed = true;
    _timer.cancel();
  }
}

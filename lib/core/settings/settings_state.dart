import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class SettingsStorage {
  Future<bool> readDark();
  Future<void> writeDark(bool value);
}

class LocalSettingsStorage implements SettingsStorage {
  SharedPreferencesAsync get _preferences => SharedPreferencesAsync();
  @override
  Future<bool> readDark() async =>
      await _preferences.getBool('dark_theme') ?? false;
  @override
  Future<void> writeDark(bool value) =>
      _preferences.setBool('dark_theme', value);
}

class SettingsState extends ChangeNotifier {
  SettingsState(this.storage);
  final SettingsStorage storage;
  bool dark = false;
  bool saving = false;
  String? error;
  Future<void> load() async {
    try {
      dark = await storage.readDark();
    } catch (_) {
      error = 'Не вдалося прочитати налаштування теми.';
    }
    notifyListeners();
  }

  Future<void> setDark(bool value) async {
    if (saving) return;
    saving = true;
    error = null;
    notifyListeners();
    try {
      await storage.writeDark(value);
      dark = value;
    } catch (_) {
      error = 'Не вдалося зберегти тему. Спробуйте ще раз.';
    } finally {
      saving = false;
      notifyListeners();
    }
  }
}

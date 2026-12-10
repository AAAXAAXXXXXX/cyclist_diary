import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import 'media_repository.dart';
import 'media_cleanup.dart';

/// Provider повідомляє інтерфейс про завантаження та помилки фотографій.
class MediaState extends ChangeNotifier {
  MediaState(this.repository, {this.cleanup});
  final MediaCleanup? cleanup;
  final MediaRepository repository;
  bool busy = false;
  String? error;
  bool _disposed = false;

  Future<String?> pickAndUpload() async {
    if (busy) return null;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Фотографії', extensions: ['jpg', 'jpeg', 'png']),
        ],
      );
      if (file == null || _disposed) return null;
      if (await file.length() > 10 * 1024 * 1024) {
        throw ArgumentError('Розмір фото не має перевищувати 10 МБ.');
      }
      final url = await repository.upload(await file.readAsBytes());
      try {
        await cleanup?.track([url], hold: true);
      } catch (_) {
        await repository.delete(url);
        rethrow;
      }
      return url;
    } catch (exception) {
      error = exception is ArgumentError
          ? exception.message.toString()
          : exception is StateError
          ? exception.message
          : 'Не вдалося завантажити фото. Спробуйте ще раз.';
      return null;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    cleanup?.dispose();
    repository.dispose();
    super.dispose();
  }
}

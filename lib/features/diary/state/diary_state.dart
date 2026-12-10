import 'dart:async';

import '../data/diary_repository.dart';
import '../data/offline_diary_repository.dart';

import 'package:flutter/foundation.dart';

import '../data/diary_models.dart';

class DiaryState extends ChangeNotifier {
  DiaryState({bool withExamples = true, this.repository}) {
    if (repository != null) {
      loading = true;
      if (repository is OfflineDiaryRepository) {
        _subscriptions.add(
          (repository as OfflineDiaryRepository).changes.listen((_) {
            if (!_disposed) notifyListeners();
          }),
        );
      }
      _listen(repository!.watchBikes(), _bikes, 'bikes');
      _listen(repository!.watchRides(), _rides, 'rides');
      _listen(repository!.watchServices(), _services, 'services');
    }
    if (repository == null && withExamples) {
      _bikes.addAll(const [
        Bicycle(id: 'b1', name: 'Гірський велосипед', model: 'Trek Marlin 7'),
        Bicycle(
          id: 'b2',
          name: 'Міський велосипед',
          model: 'Giant Escape 3',
          condition: BikeCondition.service,
        ),
      ]);
      _rides.addAll([
        Ride(
          id: 'r1',
          bikeId: 'b1',
          name: 'Ранок біля озера',
          date: DateTime(2026, 9, 20),
          distance: 32.4,
          hours: 2,
          minutes: 15,
          notes: 'Тихий ліс, прохолодне повітря і зупинка з кавою біля води.',
          photos: ['assets/images/trip.png'],
        ),
        Ride(
          id: 'r2',
          bikeId: 'b2',
          name: 'Вечірня прогулянка',
          date: DateTime(2026, 9, 18),
          distance: 18.2,
          hours: 1,
          minutes: 10,
        ),
        Ride(
          id: 'r3',
          bikeId: 'b1',
          name: 'До парку та назад',
          date: DateTime(2026, 9, 15),
          distance: 12,
          hours: 0,
          minutes: 45,
        ),
      ]);
      _services.add(
        ServiceEntry(
          id: 's1',
          bikeId: 'b1',
          date: DateTime(2026, 9, 19),
          work: 'Змащення ланцюга',
          mileage: 12,
          costCents: 1250,
          notes: 'Очищено трансмісію та перевірено гальма.',
        ),
      );
    }
  }
  final DiaryRepository? repository;
  int get pendingCount => repository is OfflineDiaryRepository
      ? (repository as OfflineDiaryRepository).pendingCount
      : 0;
  String? get syncError => repository is OfflineDiaryRepository
      ? (repository as OfflineDiaryRepository).syncError
      : null;
  Future<void> retrySync() async {
    if (repository is OfflineDiaryRepository) {
      await (repository as OfflineDiaryRepository).sync();
    }
  }

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final Set<String> _loaded = {};
  final Set<String> _failedStreams = {};
  bool loading = false;
  bool saving = false;
  String? error;
  bool _disposed = false;
  void _listen<T>(Stream<List<T>> stream, List<T> target, String key) {
    _subscriptions.add(
      stream.listen(
        (items) {
          if (_disposed) return;
          target
            ..clear()
            ..addAll(items);
          _loaded.add(key);
          _failedStreams.remove(key);
          loading = _loaded.length < 3 && _failedStreams.isEmpty;
          error = _failedStreams.isEmpty ? null : 'Не вдалося завантажити частину даних. Перевірте мережу та доступ до Firestore.';
          notifyListeners();
        },
        onError: (Object e) {
          if (_disposed) return;
          loading = false;
          _failedStreams.add(key);
          error = 'Не вдалося завантажити дані. Перевірте мережу та доступ до Firestore.';
          notifyListeners();
        },
      ),
    );
  }

  Future<void> _remote(Future<void> Function() action) async {
    if (saving) throw StateError('Дочекайтеся завершення попереднього запиту.');
    saving = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } catch (e) {
      error = e is StateError
          ? e.message.toString()
          : 'Не вдалося зберегти зміни. Перевірте мережу та повторіть.';
      rethrow;
    } finally {
      saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    if (repository is OfflineDiaryRepository) {
      (repository as OfflineDiaryRepository).dispose();
    }
    super.dispose();
  }

  final List<Bicycle> _bikes = [];
  final List<Ride> _rides = [];
  final List<ServiceEntry> _services = [];
  int _sequence = 0;
  String newId() =>
      'local-${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';
  List<Bicycle> get bikes => List.unmodifiable(_bikes);
  List<Ride> get rides => List.unmodifiable(_rides);
  List<ServiceEntry> get services => List.unmodifiable(_services);
  Bicycle bike(String id) => _bikes.firstWhere((b) => b.id == id);
  double mileage(String bikeId) => _rides
      .where((r) => r.bikeId == bikeId)
      .fold(0, (sum, r) => sum + r.distance);
  double get totalDistance => _rides.fold(0, (sum, r) => sum + r.distance);
  Ride? get latestRide {
    if (_rides.isEmpty) return null;
    return _rides.reduce((a, b) => a.date.isAfter(b.date) ? a : b);
  }

  Future<void> saveBike(Bicycle value) {
    if (repository != null) return _remote(() => repository!.saveBike(value));
    _put(_bikes, value, (b) => b.id, value.id);
    return Future.value();
  }

  Future<void> saveRide(Ride value) {
    bike(value.bikeId);
    if (!value.distance.isFinite ||
        value.distance <= 0 ||
        value.hours < 0 ||
        value.minutes < 0 ||
        value.minutes > 59 ||
        value.hours * 60 + value.minutes == 0 ||
        value.photos.length > 10) {
      throw ArgumentError('Перевірте відстань, тривалість і кількість фото.');
    }
    if (repository != null) return _remote(() => repository!.saveRide(value));
    _put(_rides, value, (r) => r.id, value.id);
    return Future.value();
  }

  Future<void> saveService(ServiceEntry value) {
    bike(value.bikeId);
    if (!value.mileage.isFinite || value.mileage < 0 || value.costCents < 0) {
      throw ArgumentError('Пробіг і вартість не можуть бути від’ємними.');
    }
    if (repository != null) {
      return _remote(() => repository!.saveService(value));
    }
    _put(_services, value, (s) => s.id, value.id);
    return Future.value();
  }

  void _put<T>(List<T> list, T value, String Function(T) id, String key) {
    final index = list.indexWhere((item) => id(item) == key);
    if (index < 0) {
      list.add(value);
    } else {
      list[index] = value;
    }
    notifyListeners();
  }

  Future<String?> deleteBike(String id) async {
    if (_rides.any((r) => r.bikeId == id) ||
        _services.any((s) => s.bikeId == id)) {
      return 'Спочатку видаліть пов’язані поїздки та записи обслуговування.';
    }
    if (repository != null) {
      try {
        await _remote(() => repository!.deleteBike(id));
        return null;
      } catch (_) {
        return error;
      }
    }
    _bikes.removeWhere((b) => b.id == id);
    notifyListeners();
    return null;
  }

  Future<void> deleteRide(String id) {
    if (repository != null) return _remote(() => repository!.deleteRide(id));
    _rides.removeWhere((r) => r.id == id);
    notifyListeners();
    return Future.value();
  }

  Future<void> deleteService(String id) {
    if (repository != null) return _remote(() => repository!.deleteService(id));
    _services.removeWhere((s) => s.id == id);
    notifyListeners();
    return Future.value();
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'diary_models.dart';
import 'diary_repository.dart';

abstract interface class DiaryCache {
  Future<String?> read(String uid);
  Future<void> write(String uid, String value);
}

class PreferencesDiaryCache implements DiaryCache {
  final preferences = SharedPreferencesAsync();
  @override
  Future<String?> read(String uid) => preferences.getString('diary_v1_$uid');
  @override
  Future<void> write(String uid, String value) =>
      preferences.setString('diary_v1_$uid', value);
}

/// Черга і кеш записуються одним значенням, окремо для кожного UID.
/// Успішний локальний запис не означає підтвердження сервера.
class OfflineDiaryRepository implements DiaryRepository {
  OfflineDiaryRepository(
    this.remote,
    this.uid,
    this.cache, {
    Duration retryInterval = const Duration(seconds: 15),
  }) {
    ready = _load();
    _timer = Timer.periodic(retryInterval, (_) => unawaited(sync()));
  }
  final DiaryRepository remote;
  final String uid;
  final DiaryCache cache;
  late final Future<void> ready;
  late final Timer _timer;
  final _events = StreamController<void>.broadcast();
  final _subscriptions = <StreamSubscription<dynamic>>[];
  final Map<String, List<Map<String, dynamic>>> _base = {
    'bikes': [],
    'rides': [],
    'services': [],
  };
  final List<Map<String, dynamic>> _queue = [];
  Future<void> _serial = Future.value();
  bool _disposed = false, _syncing = false;
  String? syncError;
  int get pendingCount => _queue.length;
  Stream<void> get changes => _events.stream;

  Future<T> _locked<T>(Future<T> Function() action) {
    final result = _serial.then((_) => action());
    _serial = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  void _emit() {
    if (!_disposed) _events.add(null);
  }

  Future<void> _persist() =>
      cache.write(uid, jsonEncode({'base': _base, 'queue': _queue}));

  Future<void> _load() async {
    final saved = await cache.read(uid);
    if (saved != null) {
      final data = jsonDecode(saved) as Map<String, dynamic>;
      for (final kind in _base.keys) {
        _base[kind] = (data['base'][kind] as List)
            .map((v) => Map<String, dynamic>.from(v as Map))
            .toList();
      }
      _queue.addAll(
        (data['queue'] as List).map((v) => Map<String, dynamic>.from(v as Map)),
      );
    }
    if (_disposed) return;
    void listen<T>(
      String kind,
      Stream<List<T>> source,
      Map<String, dynamic> Function(T) encode,
    ) {
      _subscriptions.add(
        source.listen(
          (items) {
            unawaited(
              _locked(() async {
                if (_disposed) return;
                _base[kind] = items.map(encode).toList();
                try {
                  await _persist();
                } catch (_) {
                  syncError = 'Не вдалося оновити локальний кеш. Перевірте місце на диску.';
                }
                _emit();
              }),
            );
          },
          onError: (Object _) {
            syncError = 'Сервер недоступний. Показано локально збережені дані.';
            _emit();
          },
        ),
      );
    }

    listen('bikes', remote.watchBikes(), bikeMap);
    listen('rides', remote.watchRides(), rideMap);
    listen('services', remote.watchServices(), serviceMap);
    _emit();
    // Не очікуємо sync усередині ready, оскільки sync очікує ready.
    scheduleMicrotask(() => unawaited(sync()));
  }

  List<Map<String, dynamic>> _view(String kind) {
    final items = {for (final v in _base[kind]!) v['id'] as String: v};
    for (final operation in _queue.where((v) => v['kind'] == kind)) {
      final id = operation['id'] as String;
      if (operation['data'] == null) {
        items.remove(id);
      } else {
        items[id] = Map<String, dynamic>.from(operation['data'] as Map);
      }
    }
    return items.values.toList();
  }

  Stream<List<T>> _watch<T>(
    String kind,
    T Function(Map<String, dynamic>) decode,
  ) async* {
    await ready;
    if (_disposed) return;
    yield _view(kind).map(decode).toList();
    await for (final _ in _events.stream) {
      yield _view(kind).map(decode).toList();
    }
  }

  @override
  Stream<List<Bicycle>> watchBikes() => _watch('bikes', bikeFrom);
  @override
  Stream<List<Ride>> watchRides() => _watch('rides', rideFrom);
  @override
  Stream<List<ServiceEntry>> watchServices() => _watch('services', serviceFrom);

  Future<void> _enqueue(
    String kind,
    String id,
    Map<String, dynamic>? data,
  ) async {
    await ready;
    await _locked(() async {
      if (_disposed) throw StateError('Сеанс завершено.');
      final operation = <String, dynamic>{'kind': kind, 'id': id, 'data': data};
      _queue.add(operation);
      try {
        await _persist();
      } catch (_) {
        _queue.removeLast();
        throw StateError(
          'Не вдалося зберегти на пристрої. Перевірте вільне місце.',
        );
      }
      _emit();
    });
    unawaited(sync());
  }

  @override
  Future<void> saveBike(Bicycle v) => _enqueue('bikes', v.id, bikeMap(v));
  @override
  Future<void> saveRide(Ride v) => _enqueue('rides', v.id, rideMap(v));
  @override
  Future<void> saveService(ServiceEntry v) =>
      _enqueue('services', v.id, serviceMap(v));
  @override
  Future<void> deleteBike(String id) => _enqueue('bikes', id, null);
  @override
  Future<void> deleteRide(String id) => _enqueue('rides', id, null);
  @override
  Future<void> deleteService(String id) => _enqueue('services', id, null);

  Future<void> sync() async {
    try {
      await ready;
    } catch (_) {
      return;
    }
    if (_disposed || _syncing) return;
    _syncing = true;
    try {
      while (!_disposed && _queue.isNotEmpty) {
        final op = _queue.first;
        final data = op['data'] == null
            ? null
            : Map<String, dynamic>.from(op['data'] as Map);
        final id = op['id'] as String;
        // Не перериваємо запит тайм-аутом: він може завершитись на сервері
        // пізніше. Повтор після перезапуску безпечний завдяки стабільному ID.
        switch (op['kind']) {
          case 'bikes':
            if (data == null) {
              await remote.deleteBike(id);
            } else {
              await remote.saveBike(bikeFrom(data));
            }
          case 'rides':
            if (data == null) {
              await remote.deleteRide(id);
            } else {
              await remote.saveRide(rideFrom(data));
            }
          case 'services':
            if (data == null) {
              await remote.deleteService(id);
            } else {
              await remote.saveService(serviceFrom(data));
            }
        }
        if (_disposed) return;
        await _locked(() async {
          final kind = op['kind'] as String;
          _base[kind]!.removeWhere((v) => v['id'] == id);
          if (data != null) _base[kind]!.add(data);
          _queue.removeAt(0);
          try {
            await _persist();
          } catch (_) {
            _queue.insert(0, op);
            rethrow;
          }
          syncError = null;
          _emit();
        });
      }
    } catch (e) {
      syncError = e is StateError ? e.message : 'Зміни збережено на пристрої. Синхронізація ще не завершена; перевірте інтернет або права доступу.';
      _emit();
    } finally {
      _syncing = false;
    }
  }

  void dispose() {
    _disposed = true;
    _timer.cancel();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_events.close());
  }

  static Map<String, dynamic> bikeMap(Bicycle v) => {
    'id': v.id,
    'name': v.name,
    'model': v.model,
    'condition': v.condition.name,
    'photo': v.photo,
  };
  static Bicycle bikeFrom(Map<String, dynamic> v) => Bicycle(
    id: v['id'],
    name: v['name'],
    model: v['model'],
    condition: BikeCondition.values.byName(v['condition']),
    photo: v['photo'],
  );
  static Map<String, dynamic> rideMap(Ride v) => {
    'id': v.id,
    'bikeId': v.bikeId,
    'name': v.name,
    'date': v.date.toIso8601String(),
    'distance': v.distance,
    'hours': v.hours,
    'minutes': v.minutes,
    'notes': v.notes,
    'photos': v.photos,
  };
  static Ride rideFrom(Map<String, dynamic> v) => Ride(
    id: v['id'],
    bikeId: v['bikeId'],
    name: v['name'],
    date: DateTime.parse(v['date']),
    distance: (v['distance'] as num).toDouble(),
    hours: v['hours'],
    minutes: v['minutes'],
    notes: v['notes'],
    photos: List<String>.from(v['photos']),
  );
  static Map<String, dynamic> serviceMap(ServiceEntry v) => {
    'id': v.id,
    'bikeId': v.bikeId,
    'work': v.work,
    'date': v.date.toIso8601String(),
    'mileage': v.mileage,
    'costCents': v.costCents,
    'notes': v.notes,
  };
  static ServiceEntry serviceFrom(Map<String, dynamic> v) => ServiceEntry(
    id: v['id'],
    bikeId: v['bikeId'],
    work: v['work'],
    date: DateTime.parse(v['date']),
    mileage: (v['mileage'] as num).toDouble(),
    costCents: v['costCents'],
    notes: v['notes'],
  );
}

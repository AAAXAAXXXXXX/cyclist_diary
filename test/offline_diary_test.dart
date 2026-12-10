import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:cyclist_diary/features/diary/data/diary_models.dart';
import 'package:cyclist_diary/features/diary/data/diary_repository.dart';
import 'package:cyclist_diary/features/diary/data/offline_diary_repository.dart';
import 'package:cyclist_diary/features/diary/state/diary_state.dart';

class Cache implements DiaryCache {
  final values = <String, String>{};
  bool failWrites = false;
  @override
  Future<String?> read(String uid) async => values[uid];
  @override
  Future<void> write(String uid, String value) async {
    if (failWrites) throw StateError('disk full');
    values[uid] = value;
  }
}

class Remote implements DiaryRepository {
  bool online = false;
  final calls = <String>[];
  Future<void> call(String operation) async {
    if (!online) throw StateError('offline');
    calls.add(operation);
  }

  @override
  Stream<List<Bicycle>> watchBikes() => const Stream.empty();
  @override
  Stream<List<Ride>> watchRides() => const Stream.empty();
  @override
  Stream<List<ServiceEntry>> watchServices() => const Stream.empty();
  @override
  Future<void> saveBike(Bicycle v) => call('bike:${v.id}:${v.name}');
  @override
  Future<void> saveRide(Ride v) => call('ride:${v.bikeId}');
  @override
  Future<void> saveService(ServiceEntry v) => call('service:${v.bikeId}');
  @override
  Future<void> deleteBike(String id) => call('delete-bike:$id');
  @override
  Future<void> deleteRide(String id) => call('delete-ride:$id');
  @override
  Future<void> deleteService(String id) => call('delete-service:$id');
}

Future<void> tick() => Future<void>.delayed(const Duration(milliseconds: 10));
void main() {
  test(
    'Offline create survives restart, preserves order and isolates accounts',
    () async {
      final cache = Cache();
      final remote = Remote();
      var repo = OfflineDiaryRepository(remote, 'alice', cache);
      await repo.saveBike(const Bicycle(id: 'b', name: 'Bike', model: 'M'));
      await repo.saveRide(
        Ride(
          id: 'r',
          bikeId: 'b',
          name: 'Ride',
          date: DateTime(2026),
          distance: 12,
          hours: 1,
          minutes: 0,
        ),
      );
      await tick();
      expect(repo.pendingCount, 2);
      repo.dispose();
      repo = OfflineDiaryRepository(remote, 'alice', cache);
      expect((await repo.watchBikes().first).single.name, 'Bike');
      expect((await repo.watchRides().first).single.distance, 12);
      final bob = OfflineDiaryRepository(remote, 'bob', cache);
      expect(await bob.watchBikes().first, isEmpty);
      bob.dispose();
      await tick();
      remote.online = true;
      await repo.sync();
      expect(remote.calls, ['bike:b:Bike', 'ride:b']);
      expect(repo.pendingCount, 0);
      repo.dispose();
      final restored = OfflineDiaryRepository(remote, 'alice', cache);
      expect((await restored.watchRides().first).single.id, 'r');
      restored.dispose();
    },
  );
  test(
    'Disk failure rejects save without adding a pending operation',
    () async {
      final cache = Cache()..failWrites = true;
      final repo = OfflineDiaryRepository(Remote(), 'alice', cache);
      await expectLater(
        repo.saveBike(const Bicycle(id: 'b', name: 'B', model: 'M')),
        throwsStateError,
      );
      expect(repo.pendingCount, 0);
      expect(await repo.watchBikes().first, isEmpty);
      repo.dispose();
    },
  );
  test('Offline edit and deletion survive restart and sync in order', () async {
    final cache = Cache();
    final remote = Remote();
    var repo = OfflineDiaryRepository(remote, 'alice', cache);
    await repo.saveBike(const Bicycle(id: 'b', name: 'First', model: 'M'));
    await repo.saveBike(const Bicycle(id: 'b', name: 'Edited', model: 'M'));
    await repo.deleteBike('b');
    await tick();
    repo.dispose();
    repo = OfflineDiaryRepository(remote, 'alice', cache);
    expect(await repo.watchBikes().first, isEmpty);
    await tick();
    remote.online = true;
    await repo.sync();
    expect(remote.calls, ['bike:b:First', 'bike:b:Edited', 'delete-bike:b']);
    repo.dispose();
  });
  test(
    '1000 in-memory rides: insertion and overview totals under one second',
    () async {
      final cache = Cache();
      final remote = Remote();
      // Measures in-memory state operations, not disk or native UI latency.
      final state = DiaryState(withExamples: false);
      await state.saveBike(const Bicycle(id: 'b', name: 'B', model: 'M'));
      final clock = Stopwatch()..start();
      for (var i = 0; i < 1000; i++) {
        await state.saveRide(
          Ride(
            id: 'r$i',
            bikeId: 'b',
            name: 'Ride $i',
            date: DateTime(2026),
            distance: 10,
            hours: 1,
            minutes: 0,
          ),
        );
      }
      expect(state.totalDistance, 10000);
      expect(state.mileage('b'), 10000);
      expect(clock.elapsedMilliseconds, lessThan(1000));
      state.dispose();
      final repo = OfflineDiaryRepository(remote, 'alice', cache);
      await repo.ready;
      repo.dispose();
    },
  );
}

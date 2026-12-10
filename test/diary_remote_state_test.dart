import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:cyclist_diary/features/diary/data/diary_models.dart';
import 'package:cyclist_diary/features/diary/data/diary_repository.dart';
import 'package:cyclist_diary/features/diary/state/diary_state.dart';

class RemoteFake implements DiaryRepository {
  final bikes = StreamController<List<Bicycle>>();
  final rides = StreamController<List<Ride>>();
  final services = StreamController<List<ServiceEntry>>();
  final save = Completer<void>();
  @override
  Stream<List<Bicycle>> watchBikes() => bikes.stream;
  @override
  Stream<List<Ride>> watchRides() => rides.stream;
  @override
  Stream<List<ServiceEntry>> watchServices() => services.stream;
  @override
  Future<void> saveBike(Bicycle value) => save.future;
  @override
  Future<void> saveRide(Ride value) async {}
  @override
  Future<void> saveService(ServiceEntry value) async {}
  @override
  Future<void> deleteBike(String id) async {}
  @override
  Future<void> deleteRide(String id) async {}
  @override
  Future<void> deleteService(String id) async {}
  Future<void> close() async {
    await bikes.close();
    await rides.close();
    await services.close();
  }
}

void main() {
  test('Помилка одного потоку не приховується успіхом іншого', () async {
    final repo = RemoteFake();
    final state = DiaryState(repository: repo);
    expect(state.bikes, isEmpty);
    expect(state.loading, isTrue);
    repo.bikes.addError(StateError('permission denied'));
    repo.rides.add([]);
    repo.services.add([]);
    await Future<void>.delayed(Duration.zero);
    expect(state.error, isNotNull);
    expect(state.loading, isFalse);
    repo.bikes.add([]);
    await Future<void>.delayed(Duration.zero);
    expect(state.error, isNull);
    expect(state.loading, isFalse);
    state.dispose();
    await repo.close();
  });
  test(
    'Невдалий запис не додає фальшивих локальних даних і знімає saving',
    () async {
      final repo = RemoteFake();
      final state = DiaryState(repository: repo);
      const bike = Bicycle(id: 'b1', name: 'Test', model: 'Test');
      final pending = state.saveBike(bike);
      expect(state.saving, isTrue);
      expect(state.bikes, isEmpty);
      final expectation = expectLater(pending, throwsStateError);
      repo.save.completeError(StateError('Мережа недоступна'));
      await expectation;
      expect(state.saving, isFalse);
      expect(state.error, contains('Мережа'));
      expect(state.bikes, isEmpty);
      state.dispose();
      await repo.close();
    },
  );
}

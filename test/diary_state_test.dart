import 'package:flutter_test/flutter_test.dart';
import 'package:cyclist_diary/features/diary/data/diary_models.dart';
import 'package:cyclist_diary/features/diary/state/diary_state.dart';
import 'package:cyclist_diary/core/settings/settings_state.dart';

class MemorySettings implements SettingsStorage {
  bool value = false;
  bool fail = false;
  @override
  Future<bool> readDark() async => value;
  @override
  Future<void> writeDark(bool value) async {
    if (fail) throw StateError('storage unavailable');
    this.value = value;
  }
}

void main() {
  test(
    'CRUD updates mileage, notifies listeners and prevents orphan records',
    () async {
      final state = DiaryState(withExamples: false);
      var changes = 0;
      state.addListener(() => changes++);
      state.saveBike(const Bicycle(id: 'b', name: 'Мій', model: 'Trek'));
      state.saveRide(
        Ride(
          id: 'r',
          bikeId: 'b',
          name: 'Парк',
          date: DateTime(2026),
          distance: 10,
          hours: 0,
          minutes: 30,
        ),
      );
      expect(state.mileage('b'), 10);
      expect(await state.deleteBike('b'), isNotNull);
      state.saveRide(
        Ride(
          id: 'r',
          bikeId: 'b',
          name: 'Парк',
          date: DateTime(2026),
          distance: 20,
          hours: 1,
          minutes: 0,
        ),
      );
      expect(state.totalDistance, 20);
      expect(state.rides.length, 1);
      state.deleteRide('r');
      expect(state.mileage('b'), 0);
      state.saveService(
        ServiceEntry(
          id: 's',
          bikeId: 'b',
          date: DateTime(2026),
          work: 'Ланцюг',
          mileage: 20,
          costCents: 2550,
        ),
      );
      expect(state.services.single.cost, '25.50');
      expect(await state.deleteBike('b'), isNotNull);
      state.deleteService('s');
      expect(await state.deleteBike('b'), isNull);
      expect(state.bikes, isEmpty);
      expect(changes, 7);
      state.dispose();
    },
  );
  test('Invalid duration, distance and foreign bicycle are rejected', () {
    final state = DiaryState();
    Ride ride({double distance = 1, int minutes = 1, String bike = 'b1'}) =>
        Ride(
          id: 'x',
          bikeId: bike,
          name: 'X',
          date: DateTime(2026),
          distance: distance,
          hours: 0,
          minutes: minutes,
        );
    expect(() => state.saveRide(ride(distance: -1)), throwsArgumentError);
    expect(
      () => state.saveRide(ride(distance: double.nan)),
      throwsArgumentError,
    );
    expect(() => state.saveRide(ride(minutes: 0)), throwsArgumentError);
    expect(() => state.saveRide(ride(minutes: 60)), throwsArgumentError);
    expect(() => state.saveRide(ride(bike: 'missing')), throwsStateError);
    expect(() => state.bikes.clear(), throwsUnsupportedError);
  });
  test('New session does not inherit previous session changes', () {
    final first = DiaryState();
    first.saveBike(const Bicycle(id: 'private', name: 'Мій', model: 'X'));
    final second = DiaryState();
    expect(second.bikes.any((b) => b.id == 'private'), isFalse);
  });
  test(
    'Theme restores through storage; failed writes preserve previous value',
    () async {
      final storage = MemorySettings();
      final state = SettingsState(storage);
      await state.setDark(true);
      final restored = SettingsState(storage);
      await restored.load();
      expect(restored.dark, isTrue);
      storage.fail = true;
      await restored.setDark(false);
      expect(restored.dark, isTrue);
      expect(restored.error, isNotNull);
      expect(restored.saving, isFalse);
    },
  );
}

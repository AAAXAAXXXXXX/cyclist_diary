import 'package:cloud_firestore/cloud_firestore.dart';

import 'diary_models.dart';

/// Джерело даних можна замінити в тестах без справжнього Firebase.
abstract interface class DiaryRepository {
  Stream<List<Bicycle>> watchBikes();
  Stream<List<Ride>> watchRides();
  Stream<List<ServiceEntry>> watchServices();
  Future<void> saveBike(Bicycle value);
  Future<void> saveRide(Ride value);
  Future<void> saveService(ServiceEntry value);
  Future<void> deleteBike(String id);
  Future<void> deleteRide(String id);
  Future<void> deleteService(String id);
}

class FirestoreDiaryRepository implements DiaryRepository {
  FirestoreDiaryRepository(this.db, this.uid, {this.trackPhotos});
  final Future<void> Function(Iterable<String>)? trackPhotos;
  Future<void> _track(String kind, String id) async {
    if (trackPhotos == null) return;
    final data = (await collection(
      kind,
    ).doc(id).get(const GetOptions(source: Source.server))).data();
    if (data == null) return;
    await trackPhotos!([
      if (data['photo'] is String) data['photo'] as String,
      ...List<String>.from(data['photos'] ?? []),
    ]);
  }

  final FirebaseFirestore db;
  final String uid;
  CollectionReference<Map<String, dynamic>> collection(String name) =>
      db.collection('users').doc(uid).collection(name);

  @override
  Stream<List<Bicycle>> watchBikes() =>
      collection('bikes')
          .snapshots(includeMetadataChanges: true)
          .where((s) => !s.metadata.isFromCache)
          .map(
            (s) => s.docs
                .map(
                  (d) => Bicycle(
                    id: d.id,
                    name: d.data()['name'] as String,
                    model: d.data()['model'] as String,
                    condition: BikeCondition.values.byName(
                      d.data()['condition'] as String,
                    ),
                    photo: d.data()['photo'] as String?,
                  ),
                )
                .toList(),
          );
  @override
  Stream<List<Ride>> watchRides() =>
      collection('rides')
          .snapshots(includeMetadataChanges: true)
          .where((s) => !s.metadata.isFromCache)
          .map(
            (s) => s.docs.map((d) {
              final v = d.data();
              return Ride(
                id: d.id,
                bikeId: v['bikeId'] as String,
                name: v['name'] as String,
                date: (v['date'] as Timestamp).toDate(),
                distance: (v['distance'] as num).toDouble(),
                hours: v['hours'] as int,
                minutes: v['minutes'] as int,
                notes: v['notes'] as String? ?? '',
                photos: List<String>.from(v['photos'] as List? ?? []),
              );
            }).toList(),
          );
  @override
  Stream<List<ServiceEntry>> watchServices() =>
      collection('services')
          .snapshots(includeMetadataChanges: true)
          .where((s) => !s.metadata.isFromCache)
          .map(
            (s) => s.docs.map((d) {
              final v = d.data();
              return ServiceEntry(
                id: d.id,
                bikeId: v['bikeId'] as String,
                work: v['work'] as String,
                date: (v['date'] as Timestamp).toDate(),
                mileage: (v['mileage'] as num).toDouble(),
                costCents: v['costCents'] as int,
                notes: v['notes'] as String? ?? '',
              );
            }).toList(),
          );

  @override
  Future<void> saveBike(Bicycle v) async {
    await _track('bikes', v.id);
    await collection('bikes').doc(v.id).set({
      'name': v.name,
      'model': v.model,
      'condition': v.condition.name,
      'photo': v.photo,
    }, SetOptions(merge: true));
  }

  // Лічильник зв'язків у велосипеді захищає від одночасного видалення
  // велосипеда та створення поїздки з іншого пристрою.
  Future<void> _saveLinked(String kind, String id, Map<String, dynamic> data) =>
      db.runTransaction((tx) async {
        final ref = collection(kind).doc(id);
        final old = await tx.get(ref);
        final oldBike = old.data()?['bikeId'] as String?;
        final newBike = data['bikeId'] as String;
        final bike = collection('bikes').doc(newBike);
        final existing = await tx.get(bike);
        if (!existing.exists) throw StateError('Велосипед уже видалено.');
        if (oldBike != newBike) {
          if (oldBike != null) {
            tx.update(collection('bikes').doc(oldBike), {
              'links': FieldValue.increment(-1),
            });
          }
          tx.update(bike, {'links': FieldValue.increment(1)});
        }
        tx.set(ref, data);
      });
  @override
  Future<void> saveRide(Ride v) async {
    await _track('rides', v.id);
    await _saveLinked('rides', v.id, {
      'bikeId': v.bikeId,
      'name': v.name,
      'date': Timestamp.fromDate(v.date),
      'distance': v.distance,
      'hours': v.hours,
      'minutes': v.minutes,
      'notes': v.notes,
      'photos': v.photos,
    });
  }

  @override
  Future<void> saveService(ServiceEntry v) => _saveLinked('services', v.id, {
    'bikeId': v.bikeId,
    'work': v.work,
    'date': Timestamp.fromDate(v.date),
    'mileage': v.mileage,
    'costCents': v.costCents,
    'notes': v.notes,
  });
  @override
  Future<void> deleteBike(String id) async {
    await _track('bikes', id);
    await db.runTransaction((tx) async {
      final ref = collection('bikes').doc(id);
      final v = await tx.get(ref);
      if ((v.data()?['links'] as num? ?? 0) > 0) {
        throw StateError(
          'Спочатку видаліть пов’язані поїздки та обслуговування.',
        );
      }
      tx.delete(ref);
    });
  }

  Future<void> _deleteLinked(String kind, String id) =>
      db.runTransaction((tx) async {
        final ref = collection(kind).doc(id);
        final v = await tx.get(ref);
        if (!v.exists) return;
        tx.update(collection('bikes').doc(v.data()!['bikeId'] as String), {
          'links': FieldValue.increment(-1),
        });
        tx.delete(ref);
      });
  @override
  Future<void> deleteRide(String id) async {
    await _track('rides', id);
    await _deleteLinked('rides', id);
  }

  @override
  Future<void> deleteService(String id) => _deleteLinked('services', id);
}

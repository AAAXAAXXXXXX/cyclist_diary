enum BikeCondition {
  ready('Справний'),
  service('Потребує обслуговування'),
  repair('У ремонті');

  const BikeCondition(this.label);
  final String label;
}

class Bicycle {
  const Bicycle({
    required this.id,
    required this.name,
    required this.model,
    this.condition = BikeCondition.ready,
    this.photo,
  });
  final String id, name, model;
  final BikeCondition condition;
  final String? photo;
}

class Ride {
  Ride({
    required this.id,
    required this.bikeId,
    required this.name,
    required this.date,
    required this.distance,
    required this.hours,
    required this.minutes,
    this.notes = '',
    List<String> photos = const [],
  }) : photos = List.unmodifiable(photos);
  final String id, bikeId, name, notes;
  final DateTime date;
  final double distance;
  final int hours, minutes;
  final List<String> photos;
}

class ServiceEntry {
  const ServiceEntry({
    required this.id,
    required this.bikeId,
    required this.date,
    required this.work,
    required this.mileage,
    required this.costCents,
    this.notes = '',
  });
  final String id, bikeId, work, notes;
  final DateTime date;
  final double mileage;
  final int costCents;
  String get cost =>
      '${costCents ~/ 100}.${(costCents % 100).toString().padLeft(2, '0')}';
}

String diaryDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';

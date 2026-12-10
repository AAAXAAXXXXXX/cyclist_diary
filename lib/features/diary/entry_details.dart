import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/diary_models.dart';
import 'state/diary_state.dart';
import 'entry_form.dart';
import 'diary_widgets.dart';

class EntryDetails extends StatelessWidget {
  const EntryDetails({super.key, required this.kind, required this.id});
  final EntryKind kind;
  final String id;
  @override
  Widget build(BuildContext context) => Consumer<DiaryState>(
    builder: (context, state, child) {
      final bike = kind == EntryKind.bike
          ? state.bikes.where((b) => b.id == id).firstOrNull
          : null;
      final ride = kind == EntryKind.ride
          ? state.rides.where((r) => r.id == id).firstOrNull
          : null;
      final service = kind == EntryKind.service
          ? state.services.where((s) => s.id == id).firstOrNull
          : null;
      if (bike == null && ride == null && service == null) {
        return const DetailPage(title: 'Запис видалено', children: []);
      }
      final title = bike?.name ?? ride?.name ?? service!.work;
      Widget info(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
      return DetailPage(
        title: title,
        children: [
          if (bike != null) ...[
            if (bike.photo != null) diaryPhoto(bike.photo!),
            info('Модель: ${bike.model}'),
            info('Стан: ${bike.condition.label}'),
            info('Пробіг: ${state.mileage(bike.id).toStringAsFixed(1)} км'),
            info('Історія обслуговування'),
            if (!state.services.any((s) => s.bikeId == id))
              const Text('Записів обслуговування ще немає'),
            for (final s in state.services.where((s) => s.bikeId == id))
              ListTile(
                title: Text(s.work),
                subtitle: Text('${diaryDate(s.date)} · ${s.cost} USD'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openDiaryPage(
                  context,
                  EntryDetails(kind: EntryKind.service, id: s.id),
                ),
              ),
          ],
          if (ride != null) ...[
            info(
              '${diaryDate(ride.date)} · ${(state.bikes.where((b) => b.id == ride.bikeId).firstOrNull?.name ?? 'Завантаження велосипеда…')}',
            ),
            info(
              '${ride.distance.toStringAsFixed(1)} км · ${ride.hours} год ${ride.minutes} хв',
            ),
            info('Щоденниковий запис'),
            Text(ride.notes.isEmpty ? 'Нотаток ще немає' : ride.notes),
            const SizedBox(height: 20),
            info('Фотографії'),
            if (ride.photos.isEmpty) const Text('Фотографій ще немає'),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final src in ride.photos)
                  InkWell(
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (context) => Dialog(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: InteractiveViewer(
                                child: diaryPhoto(src, height: 500),
                              ),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Закрити'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    child: diaryPhoto(src),
                  ),
              ],
            ),
          ],
          if (service != null) ...[
            info(
              'Велосипед: ${(state.bikes.where((b) => b.id == service.bikeId).firstOrNull?.name ?? 'Завантаження велосипеда…')}',
            ),
            info('Дата: ${diaryDate(service.date)}'),
            info(
              'Пробіг на момент робіт: ${service.mileage.toStringAsFixed(1)} км',
            ),
            info('Вартість: ${service.cost} USD'),
            Text(service.notes.isEmpty ? 'Приміток немає' : service.notes),
          ],
          const SizedBox(height: 24),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton(
                onPressed: () => openDiaryPage(
                  context,
                  EntryForm(
                    kind: kind,
                    bicycle: bike,
                    ride: ride,
                    service: service,
                  ),
                ),
                child: const Text('Редагувати'),
              ),
              OutlinedButton(
                onPressed: state.saving
                    ? null
                    : () async {
                        if (!await confirmDelete(context, title) ||
                            !context.mounted) {
                          return;
                        }
                        String? error;
                        try {
                          switch (kind) {
                            case EntryKind.bike:
                              error = await state.deleteBike(id);
                            case EntryKind.ride:
                              await state.deleteRide(id);
                            case EntryKind.service:
                              await state.deleteService(id);
                          }
                        } catch (_) {
                          error = state.error;
                        }
                        if (!context.mounted) return;
                        if (error != null) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(error)));
                        } else {
                          Navigator.pop(context);
                        }
                      },
                child: const Text('Видалити'),
              ),
            ],
          ),
        ],
      );
    },
  );
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/diary_models.dart';
import 'state/diary_state.dart';
import 'entry_form.dart';
import 'entry_details.dart';
import 'diary_widgets.dart';

class CollectionScreen extends StatelessWidget {
  const CollectionScreen({super.key, required this.kind});
  final EntryKind kind;
  @override
  Widget build(BuildContext context) => Consumer<DiaryState>(
    builder: (context, state, child) {
      if (state.loading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (state.error != null && state.bikes.isEmpty) {
        return Center(child: Text(state.error!));
      }
      final title = switch (kind) {
        EntryKind.bike => 'Велосипеди',
        EntryKind.ride => 'Поїздки',
        EntryKind.service => 'Обслуговування',
      };
      final items = switch (kind) {
        EntryKind.bike =>
          state.bikes
              .map(
                (b) => (
                  b.id,
                  b.name,
                  '${b.model} · ${b.condition.label}\n${state.mileage(b.id).toStringAsFixed(1)} км',
                ),
              )
              .toList(),
        EntryKind.ride =>
          (state.rides.toList()..sort((a, b) => b.date.compareTo(a.date)))
              .map(
                (r) => (
                  r.id,
                  r.name,
                  '${diaryDate(r.date)} · ${r.distance.toStringAsFixed(1)} км · ${state.bike(r.bikeId).name}',
                ),
              )
              .toList(),
        EntryKind.service =>
          (state.services.toList()..sort((a, b) => b.date.compareTo(a.date)))
              .map(
                (s) => (
                  s.id,
                  s.work,
                  '${diaryDate(s.date)} · ${state.bike(s.bikeId).name} · ${s.cost} USD',
                ),
              )
              .toList(),
      };
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 24,
            runSpacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineLarge),
              FilledButton.icon(
                onPressed: () => openDiaryPage(context, EntryForm(kind: kind)),
                icon: const Icon(Icons.add),
                label: Text(switch (kind) {
                  EntryKind.bike => 'Додати велосипед',
                  EntryKind.ride => 'Додати поїздку',
                  EntryKind.service => 'Додати обслуговування',
                }),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text('Записів ще немає. Додайте перший запис.'),
            ),
          Expanded(
            child: ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final item = items[index];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 8,
                  ),
                  leading: Icon(switch (kind) {
                    EntryKind.bike => Icons.pedal_bike,
                    EntryKind.ride => Icons.route,
                    EntryKind.service => Icons.build_outlined,
                  }),
                  title: Text(item.$2),
                  subtitle: Text(item.$3),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openDiaryPage(
                    context,
                    EntryDetails(kind: kind, id: item.$1),
                  ),
                );
              },
            ),
          ),
        ],
      );
    },
  );
}

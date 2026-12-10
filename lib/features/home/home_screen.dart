import 'package:provider/provider.dart';

import '../diary/state/diary_state.dart';
import '../diary/data/diary_models.dart';
import '../diary/collection_screen.dart';
import '../diary/entry_form.dart';
import '../diary/entry_details.dart';
import '../diary/diary_widgets.dart';
import '../auth/state/auth_state.dart';

import 'package:flutter/material.dart';

import '../../core/widgets/diary_widgets.dart';
import '../profile/profile_screen.dart';
import '../auth/data/auth_repository.dart';
import '../../core/services/monitoring.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.repository});
  final AuthRepository repository;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selected = 0;
  String get name =>
      context.watch<AuthState>().user?.displayName ?? 'Велосипедист';
  @override
  void initState() {
    super.initState();
    Monitoring.screen('overview');
  }

  static const labels = [
    'Огляд',
    'Велосипеди',
    'Поїздки',
    'Обслуговування',
    'Мій профіль',
  ];
  static const icons = [
    Icons.dashboard_outlined,
    Icons.pedal_bike,
    Icons.route_outlined,
    Icons.build_outlined,
    Icons.person_outline,
  ];
  Widget navigation(bool drawer) => SafeArea(
    child: ListView(
      children: [
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Щоденник\nвелосипедиста',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
        ),
        for (var i = 0; i < labels.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: ListTile(
              leading: Icon(icons[i]),
              title: Text(labels[i]),
              selected: selected == i,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
              onTap: () {
                {
                  setState(() => selected = i);
                  Monitoring.screen(
                    ['overview', 'bikes', 'trips', 'maintenance', 'profile'][i],
                  );
                }
                if (drawer) Navigator.pop(context);
              },
            ),
          ),
      ],
    ),
  );
  Widget overview() {
    final state = context.watch<DiaryState>();
    final latest = state.latestRide;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Огляд', style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 8),
        Text('Вітаємо, $name! Твій велосипедний щоденник'),
        const SizedBox(height: 28),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final item in [
              (
                'Загальна відстань',
                '${state.totalDistance.toStringAsFixed(1)} км',
              ),
              ('Поїздки', '${state.rides.length}'),
              ('Велосипеди', '${state.bikes.length}'),
            ])
              SizedBox(
                width: 220,
                child: DiaryCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.$1),
                      const SizedBox(height: 12),
                      Text(
                        item.$2,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 28),
        Text('Остання поїздка', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        if (latest == null)
          const Text('Поїздок ще немає')
        else ...[
          if (latest.photos.isNotEmpty)
            diaryPhoto(latest.photos.first, height: 220),
          const SizedBox(height: 12),
          Text(latest.name, style: Theme.of(context).textTheme.headlineSmall),
          Text(
            '${diaryDate(latest.date)} · ${latest.distance} км · ${latest.hours} год ${latest.minutes} хв',
          ),
          const SizedBox(height: 12),
          Text(latest.notes),
          TextButton(
            onPressed: () => openDiaryPage(
              context,
              EntryDetails(kind: EntryKind.ride, id: latest.id),
            ),
            child: const Text('Переглянути поїздку'),
          ),
        ],
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            DiaryButton(
              label: 'Переглянути поїздки',
              onPressed: () => setState(() => selected = 2),
            ),
            DiaryButton(
              label: 'Мої велосипеди',
              secondary: true,
              onPressed: () => setState(() => selected = 1),
            ),
          ],
        ),
        const SizedBox(height: 20),
        for (final bike in state.bikes.where(
          (b) => b.condition != BikeCondition.ready,
        ))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.build_outlined),
            title: Text('${bike.name}: ${bike.condition.label}'),
            onTap: () => openDiaryPage(
              context,
              EntryDetails(kind: EntryKind.bike, id: bike.id),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      final content = switch (selected) {
        0 => overview(),
        1 => const CollectionScreen(kind: EntryKind.bike),
        2 => const CollectionScreen(kind: EntryKind.ride),
        3 => const CollectionScreen(kind: EntryKind.service),
        _ => ProfileScreen(repository: widget.repository),
      };
      return Scaffold(
        appBar: wide
            ? null
            : AppBar(title: const Text('Щоденник велосипедиста')),
        drawer: wide ? null : Drawer(child: navigation(true)),
        body: Column(
          children: [
            const SyncStatus(),
            Expanded(
              child: Row(
                children: [
                  if (wide)
                    SizedBox(
                      width: 250,
                      child: Material(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerLow,
                        child: navigation(false),
                      ),
                    ),
                  Expanded(
                    child: selected >= 1 && selected <= 3
                        ? Padding(
                            padding: EdgeInsets.all(wide ? 36 : 20),
                            child: content,
                          )
                        : SingleChildScrollView(
                            padding: EdgeInsets.all(wide ? 36 : 20),
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1000,
                                ),
                                child: content,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

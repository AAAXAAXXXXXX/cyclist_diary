import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:cyclist_diary/main.dart';
import 'package:cyclist_diary/core/settings/settings_state.dart';
import 'package:cyclist_diary/core/theme/diary_theme.dart';
import 'package:cyclist_diary/features/diary/state/diary_state.dart';
import 'package:cyclist_diary/features/diary/entry_form.dart';
import 'package:cyclist_diary/features/diary/entry_details.dart';

import 'widget_test.dart' show FakeAuthRepository, FakeUser;
import 'diary_state_test.dart' show MemorySettings;

const capturePath = String.fromEnvironment('SCREENSHOTS');
final captureKey = GlobalKey();
Future<void> shot(WidgetTester tester, String name) async {
  if (capturePath.isEmpty) return;
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary =
        captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(capturePath)..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> size(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  if (capturePath.isNotEmpty) {
    await tester.runAsync(() async {
      final loader = FontLoader('Roboto')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File('/System/Library/Fonts/Supplemental/Arial.ttf')
                  .readAsBytesSync(),
            ),
          ),
        );
      await loader.load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
  }
}

void main() {
  testWidgets('All main tabs and dark theme render; theme affects whole app', (
    tester,
  ) async {
    await size(tester);
    final repo = FakeAuthRepository()..user = FakeUser();
    final settings = SettingsState(MemorySettings());
    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: MyApp(
          repository: repo,
          mediaFactory: (_) => null,
          diaryFactory: (_) => DiaryState(),
          settings: settings,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () async => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    await shot(tester, '01_overview');
    for (final item in [
      ('Велосипеди', '02_bikes'),
      ('Поїздки', '03_rides'),
      ('Обслуговування', '04_services'),
      ('Мій профіль', '05_profile'),
    ]) {
      await tester.tap(find.widgetWithText(ListTile, item.$1).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shot(tester, item.$2);
    }
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(settings.dark, isTrue);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    await shot(tester, '06_dark');
    await tester.pumpWidget(const SizedBox());
    await repo.sessions.close();
  });
  testWidgets('Details and create/edit forms for every entity render', (
    tester,
  ) async {
    await size(tester);
    final state = DiaryState();
    Future<void> open(Widget page, String name) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: state,
          child: RepaintBoundary(
            key: captureKey,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: diaryTheme(),
              home: page,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shot(tester, name);
    }

    await open(
      const EntryDetails(kind: EntryKind.bike, id: 'b1'),
      '07_bike_detail',
    );
    await open(const EntryForm(kind: EntryKind.bike), '08_bike_create');
    await open(
      EntryForm(kind: EntryKind.bike, bicycle: state.bikes.first),
      '09_bike_edit',
    );
    await open(
      const EntryDetails(kind: EntryKind.ride, id: 'r1'),
      '10_ride_detail',
    );
    await tester.tap(find.byType(Image).first);
    await tester.pumpAndSettle();
    expect(find.text('Закрити'), findsOneWidget);
    await shot(tester, '17_photo');

    await open(const EntryForm(kind: EntryKind.ride), '11_ride_create');
    await open(
      EntryForm(kind: EntryKind.ride, ride: state.rides.first),
      '12_ride_edit',
    );
    await open(
      const EntryDetails(kind: EntryKind.service, id: 's1'),
      '13_service_detail',
    );
    await open(const EntryForm(kind: EntryKind.service), '14_service_create');
    await open(
      EntryForm(kind: EntryKind.service, service: state.services.first),
      '15_service_edit',
    );

    if (capturePath.isNotEmpty) {
      final files =
          Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .map((f) => f.path)
              .where((p) => p.endsWith('.dart'))
              .toList()
            ..sort();
      await open(
        Scaffold(
          appBar: AppBar(title: const Text('cyclist_diary — структура lib')),
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final path in files)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(path, style: const TextStyle(fontSize: 20)),
                  ),
              ],
            ),
          ),
        ),
        '18_structure',
      );
    }
    tester.view.physicalSize = const Size(390, 844);
    await open(
      EntryForm(kind: EntryKind.ride, ride: state.rides.first),
      '16_narrow',
    );
  });
  testWidgets(
    'Navigation supports create edit cancel and delete with confirmation',
    (tester) async {
      await size(tester);
      final repo = FakeAuthRepository()..user = FakeUser();
      await tester.pumpWidget(
        MyApp(
          repository: repo,
          mediaFactory: (_) => null,
          diaryFactory: (_) => DiaryState(),
          settings: SettingsState(MemorySettings()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Велосипеди').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Додати велосипед'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Зберегти'));
      await tester.pump();
      expect(find.text('Заповніть це поле'), findsNWidgets(2));
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Новий велосипед',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'Model X');
      await tester.tap(find.text('Зберегти'));
      await tester.pumpAndSettle();
      expect(find.text('Новий велосипед'), findsOneWidget);
      await tester.tap(find.text('Новий велосипед'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Редагувати'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'Змінений велосипед',
      );
      await tester.tap(find.text('Зберегти'));
      await tester.pumpAndSettle();
      expect(find.text('Змінений велосипед'), findsOneWidget);
      await tester.tap(find.text('Видалити'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Скасувати'));
      await tester.pumpAndSettle();
      expect(find.text('Змінений велосипед'), findsOneWidget);
      await tester.tap(find.text('Видалити'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Видалити'));
      await tester.pumpAndSettle();
      expect(find.text('Змінений велосипед'), findsNothing);
      expect(find.text('Додати велосипед'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await repo.sessions.close();
    },
  );
}

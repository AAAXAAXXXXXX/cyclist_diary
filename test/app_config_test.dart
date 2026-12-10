import 'dart:convert';
import 'dart:io';

import 'package:cyclist_diary/core/config/app_config.dart';
import 'package:cyclist_diary/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test.dart' show FakeAuthRepository;

void main() {
  test('Compiled values match the selected configuration file', () {
    AppConfig.validate();
    final config = jsonDecode(
      File('config/${AppConfig.environment}.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(AppConfig.appName, config['APP_NAME']);
    expect(AppConfig.enableLogging, config['ENABLE_LOGGING']);
  });

  testWidgets('The selected environment controls the title and DEV banner', (
    tester,
  ) async {
    final repository = FakeAuthRepository();
    await tester.pumpWidget(MyApp(repository: repository));
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
      AppConfig.appName,
    );
    expect(
      find.byWidgetPredicate((w) => w is Banner && w.message == 'DEV'),
      AppConfig.isDev ? findsOneWidget : findsNothing,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await repository.sessions.close();
  });
}

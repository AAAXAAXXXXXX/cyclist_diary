import 'dart:convert';
import 'dart:io';

import 'package:cyclist_diary/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Compiled values match the selected configuration file', () {
    AppConfig.validate();
    final config = jsonDecode(
      File('config/${AppConfig.environment}.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(AppConfig.enableLogging, config['ENABLE_LOGGING']);
  });
}

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';

class Monitoring {
  // Збій аналітики не повинен переривати вхід чи збереження профілю.
  static Future<void> event(String name) async {
    try {
      if (name == 'login') {
        await FirebaseAnalytics.instance.logLogin(loginMethod: 'password');
      } else if (name == 'sign_up') {
        await FirebaseAnalytics.instance.logSignUp(signUpMethod: 'password');
      } else {
        await FirebaseAnalytics.instance.logEvent(name: name);
      }
    } catch (error) {
      if (AppConfig.enableLogging) debugPrint('Analytics: $error');
    }
  }

  static Future<void> screen(String name) async {
    try {
      await FirebaseAnalytics.instance.logScreenView(screenName: name);
    } catch (error) {
      if (AppConfig.enableLogging) debugPrint('Analytics: $error');
    }
  }

  static Future<void> report(Object error, StackTrace stack) async {
    try {
      await FirebaseCrashlytics.instance.recordError(
        error,
        stack,
        fatal: false,
      );
    } catch (reportError) {
      if (AppConfig.enableLogging) debugPrint('Crashlytics: $reportError');
    }
  }
}

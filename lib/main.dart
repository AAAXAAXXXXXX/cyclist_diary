import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;

import 'core/media/media_repository.dart';
import 'core/media/media_state.dart';
import 'core/media/media_cleanup.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'features/diary/data/diary_repository.dart';
import 'features/diary/data/offline_diary_repository.dart';

import 'dart:async';
import 'dart:ui';

import 'package:provider/provider.dart';

import 'core/settings/settings_state.dart';
import 'features/auth/state/auth_state.dart';
import 'features/diary/state/diary_state.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';

import 'core/services/monitoring.dart';
import 'core/config/app_config.dart';
import 'core/theme/diary_theme.dart';
import 'features/auth/auth_screen.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/home/home_screen.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppConfig.validate();
  if (AppConfig.enableLogging) {
    debugPrint('Starting ${AppConfig.appName} (${AppConfig.environment})');
  }
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    FirebaseCrashlytics.instance.recordFlutterFatalError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };
  unawaited(Monitoring.event('diary_opened'));
  // Окремий запуск для перевірки Crashlytics, без зайвої кнопки в інтерфейсі.
  if (const bool.fromEnvironment('CRASHLYTICS_TEST')) {
    await Monitoring.report(StateError('LR4 test error'), StackTrace.current);
  }
  final settings = SettingsState(LocalSettingsStorage());
  await settings.load();
  runApp(MyApp(repository: AuthRepository(), settings: settings));
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    required this.repository,
    this.settings,
    this.diaryFactory,
    this.mediaFactory,
  });
  final AuthRepository repository;
  final SettingsState? settings;
  final DiaryState Function(String uid)? diaryFactory;
  final MediaState? Function(String uid)? mediaFactory;
  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthState(repository)),
      ChangeNotifierProvider(
        create: (_) => settings ?? SettingsState(LocalSettingsStorage()),
      ),
    ],
    child: Consumer2<AuthState, SettingsState>(
      builder: (context, auth, preferences, _) =>
          ChangeNotifierProvider<MediaState?>(
            key: ValueKey('media-${auth.user?.uid}'),
            create: (_) {
              final uid = auth.user?.uid;
              if (uid == null) return null;
              if (mediaFactory != null) return mediaFactory!(uid);
              final media = MediaRepository(
                uid: uid,
                token: () async {
                  final current =
                      firebase_auth.FirebaseAuth.instance.currentUser;
                  if (current?.uid != uid) return null;
                  return current?.getIdToken();
                },
              );
              final cleanup = MediaCleanup(media, () async {
                final user = firebase_auth.FirebaseAuth.instance.currentUser;
                if (user?.uid != uid) throw StateError('Сеанс завершено');
                await user!.reload();
                final used = <String>{
                  if (user.photoURL != null) user.photoURL!,
                };
                final parent = FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid);
                final bikes = await parent
                    .collection('bikes')
                    .get(const GetOptions(source: Source.server));
                final rides = await parent
                    .collection('rides')
                    .get(const GetOptions(source: Source.server));
                for (final d in bikes.docs) {
                  final url = d.data()['photo'];
                  if (url is String) used.add(url);
                }
                for (final d in rides.docs) {
                  used.addAll(List<String>.from(d.data()['photos'] ?? []));
                }
                return used;
              });
              return MediaState(media, cleanup: cleanup);
            },
            child: MaterialApp(
              title: AppConfig.appName,
              builder: (context, child) => AppConfig.isDev
                  ? Banner(
                      message: 'DEV',
                      location: BannerLocation.topEnd,
                      color: Colors.deepOrange,
                      child: child ?? const SizedBox.shrink(),
                    )
                  : child ?? const SizedBox.shrink(),
              debugShowCheckedModeBanner: false,
              theme: diaryTheme(),
              darkTheme: diaryTheme(dark: true),
              themeMode: preferences.dark ? ThemeMode.dark : ThemeMode.light,
              // Новий UID створює новий стан колекцій; дані попереднього сеансу не передаються.
              home: auth.loading
                  ? const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    )
                  : auth.sessionError != null
                  ? Scaffold(body: Center(child: Text(auth.sessionError!)))
                  : auth.user == null
                  ? AuthScreen(repository: repository)
                  : ChangeNotifierProvider(
                      key: ValueKey(auth.user!.uid),
                      create: (providerContext) =>
                          diaryFactory?.call(auth.user!.uid) ??
                          DiaryState(
                            repository: OfflineDiaryRepository(
                              FirestoreDiaryRepository(
                                FirebaseFirestore.instance,
                                auth.user!.uid,
                                trackPhotos: (urls) async => providerContext
                                    .read<MediaState?>()
                                    ?.cleanup
                                    ?.track(urls),
                              ),
                              auth.user!.uid,
                              PreferencesDiaryCache(),
                            ),
                          ),
                      child: HomeScreen(repository: repository),
                    ),
            ),
          ),
    ),
  );
}

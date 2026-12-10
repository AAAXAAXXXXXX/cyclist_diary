import 'package:cyclist_diary/features/diary/state/diary_state.dart';
import 'package:provider/provider.dart';
import 'package:cyclist_diary/features/auth/state/auth_state.dart';

import 'dart:async';

import 'package:cyclist_diary/main.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cyclist_diary/features/auth/auth_screen.dart';
import 'package:cyclist_diary/features/auth/data/auth_repository.dart';
import 'package:cyclist_diary/features/profile/profile_screen.dart';
import 'package:cyclist_diary/core/validation/validators.dart';

class FakeUser implements User {
  @override
  String get uid => 'test-user';
  @override
  String get displayName => 'Олександр';
  @override
  String get email => 'user@example.com';
  @override
  String? get photoURL => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAuthRepository extends AuthRepository {
  User? user;
  final sessions = StreamController<User?>.broadcast();
  @override
  User? get currentUser => user;
  @override
  Stream<User?> get userChanges async* {
    yield user;
    yield* sessions.stream;
  }

  @override
  Future<void> signOut() async {
    user = null;
    sessions.add(null);
  }

  int loginCalls = 0;
  int registerCalls = 0;
  int resetCalls = 0;
  int passwordCalls = 0;
  Completer<void>? pending;
  Object? failure;
  @override
  Future<void> signIn({required String email, required String password}) async {
    loginCalls++;
    if (pending != null) await pending!.future;
    if (failure != null) throw failure!;
  }

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    registerCalls++;
  }

  @override
  Future<void> resetPassword(String email) async {
    resetCalls++;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    passwordCalls++;
    if (failure != null) throw failure!;
  }
}

Future<void> openAuth(WidgetTester tester, FakeAuthRepository repo) async {
  tester.view.physicalSize = const Size(1200, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => AuthState(repo),
      child: MaterialApp(home: AuthScreen(repository: repo)),
    ),
  );
}

void main() {
  testWidgets('Restored session opens home and logout returns to login', (
    tester,
  ) async {
    final repo = FakeAuthRepository()..user = FakeUser();
    addTearDown(repo.sessions.close);
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MyApp(
        repository: repo,
        mediaFactory: (_) => null,
        diaryFactory: (_) => DiaryState(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Остання поїздка'), findsOneWidget);
    await tester.tap(find.text('Мій профіль'));
    await tester.pumpAndSettle();
    expect(find.textContaining('user@example.com'), findsOneWidget);
    await tester.tap(find.text('Вийти з облікового запису'));
    await tester.pumpAndSettle();
    expect(find.text('Увійти'), findsOneWidget);
    expect(find.text('Остання поїздка'), findsNothing);
  });

  test('Email, required name, password and HTTPS validation', () {
    expect(Validators.email('wrong'), isNotNull);
    expect(Validators.email('a@b.example'), isNull);
    expect(Validators.requiredText('   '), isNotNull);
    expect(Validators.password('12345'), isNotNull);
    expect(Validators.httpsUrl('http://example.com/a.png'), isNotNull);
    expect(Validators.httpsUrl('https://example.com/a.png'), isNull);
  });

  testWidgets(
    'Invalid login never calls Firebase; pending login blocks duplicate submission and shows server error',
    (tester) async {
      final repo = FakeAuthRepository();
      await openAuth(tester, repo);
      await tester.tap(find.text('Увійти'));
      await tester.pump();
      expect(repo.loginCalls, 0);
      expect(find.text('Введіть електронну пошту'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'user@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      repo.pending = Completer<void>();
      repo.failure = FirebaseAuthException(code: 'invalid-credential');
      await tester.tap(find.text('Увійти'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(repo.loginCalls, 1);
      repo.pending!.complete();
      await tester.pumpAndSettle();
      expect(find.textContaining('Неправильна пошта'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'Registration checks name and matching passwords before submission',
    (tester) async {
      final repo = FakeAuthRepository();
      await openAuth(tester, repo);
      await tester.tap(find.text('Зареєструватися'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(1), 'user@example.com');
      await tester.enterText(fields.at(2), 'password123');
      await tester.enterText(fields.at(3), 'different');
      await tester.tap(find.text('Зареєструватися'));
      await tester.pump();
      expect(repo.registerCalls, 0);
      expect(find.text('Паролі не збігаються'), findsOneWidget);
      await tester.enterText(fields.at(0), 'Олександр');
      await tester.enterText(fields.at(3), 'password123');
      await tester.tap(find.text('Зареєструватися'));
      await tester.pumpAndSettle();
      expect(repo.registerCalls, 1);
    },
  );

  testWidgets(
    'Recovery validates email and displays neutral confirmation on a narrow screen',
    (tester) async {
      final repo = FakeAuthRepository();
      await openAuth(tester, repo);
      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      await tester.tap(find.text('Забули пароль?'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Надіслати інструкції'));
      await tester.pump();
      expect(repo.resetCalls, 0);
      await tester.enterText(find.byType(TextFormField), 'user@example.com');
      await tester.tap(find.text('Надіслати інструкції'));
      await tester.pumpAndSettle();
      expect(repo.resetCalls, 1);
      expect(find.textContaining('Якщо обліковий запис'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Password change shows reauthentication error and preserves form',
    (tester) async {
      final repo = FakeAuthRepository()
        ..failure = FirebaseAuthException(code: 'requires-recent-login');
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthState(repo),
          child: MaterialApp(home: ChangePasswordScreen(repository: repo)),
        ),
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'oldpassword');
      await tester.enterText(fields.at(1), 'newpassword');
      await tester.enterText(fields.at(2), 'newpassword');
      await tester.tap(find.text('Змінити пароль'));
      await tester.pumpAndSettle();
      expect(repo.passwordCalls, 1);
      expect(find.textContaining('Потрібно повторно увійти'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(3));
    },
  );
}

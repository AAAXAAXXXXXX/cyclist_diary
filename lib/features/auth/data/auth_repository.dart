import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/services/monitoring.dart';

class AuthRepository {
  FirebaseAuth get _auth => FirebaseAuth.instance;
  Stream<User?> get userChanges => _auth.userChanges();
  User? get currentUser => _auth.currentUser;

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await result.user!.updateDisplayName(name.trim());
    unawaited(Monitoring.event('sign_up'));
  }

  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    unawaited(Monitoring.event('login'));
  }

  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      // Однакове підтвердження не розкриває існування облікового запису.
      if (error.code != 'user-not-found') rethrow;
    }
    unawaited(Monitoring.event('password_reset_requested'));
  }

  Future<void> updateProfile({required String name, String? photoUrl}) async {
    final user = _requireUser();
    if (photoUrl == null && user.photoURL != null) {
      await _saveWithoutPhoto(user, name.trim());
    } else {
      await user.updateProfile(displayName: name.trim(), photoURL: photoUrl);
    }
    await user.reload();
    unawaited(Monitoring.event('profile_updated'));
  }

  Future<void> _saveWithoutPhoto(User user, String name) async {
    final token = await user.getIdToken();
    if (token == null) {
      throw FirebaseAuthException(code: 'requires-recent-login');
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      await (() async {
        final request = await client.postUrl(
          Uri.https('identitytoolkit.googleapis.com', '/v1/accounts:update', {
            'key': _auth.app.options.apiKey,
          }),
        );
        request.headers.contentType = ContentType.json;
        request.write(
          jsonEncode({
            'idToken': token,
            'displayName': name,
            'deleteAttribute': ['PHOTO_URL'],
          }),
        );
        final response = await request.close();
        final body = await utf8.decoder.bind(response).join();
        if (response.statusCode != 200) {
          final data = jsonDecode(body) as Map<String, dynamic>;
          final message = (data['error']?['message'] as String?) ?? '';
          final code = switch (message.split(' : ').first) {
            'INVALID_ID_TOKEN' || 'TOKEN_EXPIRED' => 'requires-recent-login',
            'USER_DISABLED' => 'user-disabled',
            'TOO_MANY_ATTEMPTS_TRY_LATER' => 'too-many-requests',
            _ => 'profile-update-failed',
          };
          throw FirebaseAuthException(code: code);
        }
      })().timeout(const Duration(seconds: 30));
    } on IOException {
      throw FirebaseAuthException(code: 'network-request-failed');
    } on TimeoutException {
      throw FirebaseAuthException(code: 'network-request-failed');
    } finally {
      client.close(force: true);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _requireUser();
    final credential = EmailAuthProvider.credential(
      email: user.email!,
      password: currentPassword,
    );
    // Повторна автентифікація підтверджує особу перед зміною пароля.
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
    unawaited(Monitoring.event('password_changed'));
  }

  Future<void> signOut() async {
    await _auth.signOut();
    unawaited(Monitoring.event('logout'));
  }

  User _requireUser() =>
      currentUser ??
      (throw FirebaseAuthException(code: 'requires-recent-login'));

  static String errorMessage(Object error) {
    if (error is! FirebaseAuthException) {
      return 'Не вдалося виконати дію. Спробуйте ще раз.';
    }
    return switch (error.code) {
      'invalid-credential' || 'wrong-password' || 'user-not-found' =>
        'Неправильна пошта або пароль. Перевірте введені дані.',
      'email-already-in-use' =>
        'Ця пошта вже зареєстрована. Увійдіть або відновіть пароль.',
      'invalid-email' => 'Некоректна електронна пошта.',
      'weak-password' => 'Пароль надто слабкий. Виберіть складніший пароль.',
      'network-request-failed' =>
        'Немає зв’язку із сервером. Перевірте інтернет.',
      'too-many-requests' => 'Забагато спроб. Спробуйте пізніше.',
      'requires-recent-login' || 'user-token-expired' => 'Потрібно повторно увійти. Вийдіть з облікового запису та увійдіть знову.',
      'user-disabled' => 'Цей обліковий запис заблоковано.',
      'operation-not-allowed' =>
        'Вхід через пошту та пароль наразі недоступний.',
      _ => 'Не вдалося виконати дію. Спробуйте ще раз.',
    };
  }
}

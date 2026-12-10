import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../data/auth_repository.dart';

class AuthState extends ChangeNotifier {
  AuthState(this.repository) {
    _subscription = repository.userChanges.listen(
      (value) {
        user = value;
        loading = false;
        sessionError = null;
        notifyListeners();
      },
      onError: (Object error) {
        loading = false;
        sessionError = AuthRepository.errorMessage(error);
        notifyListeners();
      },
    );
  }
  final AuthRepository repository;
  late final StreamSubscription<User?> _subscription;
  User? user;
  bool loading = true;
  bool busy = false;
  String? sessionError;
  bool _disposed = false;
  Future<void> _run(Future<void> Function() action) async {
    if (busy) throw StateError('Запит уже виконується');
    busy = true;
    notifyListeners();
    try {
      await action();
      user = repository.currentUser;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> signIn({required String email, required String password}) =>
      _run(() => repository.signIn(email: email, password: password));
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) => _run(
    () => repository.signUp(name: name, email: email, password: password),
  );
  Future<void> resetPassword(String email) =>
      _run(() => repository.resetPassword(email));
  Future<void> updateProfile({required String name, String? photoUrl}) =>
      _run(() => repository.updateProfile(name: name, photoUrl: photoUrl));
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => _run(
    () => repository.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    ),
  );
  Future<void> signOut() => _run(repository.signOut);
  @override
  void dispose() {
    _disposed = true;
    _subscription.cancel();
    super.dispose();
  }
}

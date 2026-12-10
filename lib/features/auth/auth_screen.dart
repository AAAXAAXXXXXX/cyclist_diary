import 'package:provider/provider.dart';

import 'state/auth_state.dart';

import 'package:flutter/material.dart';

import '../../core/widgets/diary_widgets.dart';
import '../../core/validation/validators.dart';
import '../../core/services/monitoring.dart';
import 'data/auth_repository.dart';

enum AuthPage { login, register, recovery }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.repository});
  final AuthRepository repository;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  AuthPage page = AuthPage.login;
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final repeat = TextEditingController();
  bool sent = false;
  bool get busy => context.read<AuthState>().busy;
  String? error;
  GlobalKey<FormState> formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    Monitoring.screen('login');
  }

  Future<void> submit() async {
    if (busy || !formKey.currentState!.validate()) return;
    setState(() {
      error = null;
      sent = false;
    });
    try {
      switch (page) {
        case AuthPage.login:
          await context.read<AuthState>().signIn(
            email: email.text,
            password: password.text,
          );
        case AuthPage.register:
          await context.read<AuthState>().signUp(
            name: name.text,
            email: email.text,
            password: password.text,
          );
        case AuthPage.recovery:
          await context.read<AuthState>().resetPassword(email.text);
          if (mounted) setState(() => sent = true);
      }
    } catch (e) {
      if (mounted) setState(() => error = AuthRepository.errorMessage(e));
    }
  }

  String get title => switch (page) {
    AuthPage.login => 'Вхід',
    AuthPage.register => 'Реєстрація',
    AuthPage.recovery => 'Відновлення пароля',
  };
  void navigate(AuthPage next) => setState(() {
    page = next;
    formKey = GlobalKey<FormState>();
    error = null;
    Monitoring.screen(next.name);
    sent = false;
    password.clear();
    repeat.clear();
  });
  @override
  void dispose() {
    for (final c in [name, email, password, repeat]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AuthState>();
    final form = Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 8),
          const SizedBox(height: 32),
          if (page == AuthPage.register)
            DiaryField(
              label: 'Ім’я',
              controller: name,
              validator: Validators.requiredText,
              enabled: !busy,
            ),
          DiaryField(
            label: 'Електронна пошта',
            controller: email,
            email: true,
            validator: Validators.email,
            enabled: !busy,
          ),
          if (page != AuthPage.recovery)
            DiaryField(
              label: 'Пароль',
              controller: password,
              password: true,
              enabled: !busy,
              validator: page == AuthPage.register
                  ? Validators.password
                  : Validators.requiredText,
            ),
          if (page == AuthPage.register)
            DiaryField(
              label: 'Повторіть пароль',
              controller: repeat,
              enabled: !busy,
              validator: (value) => value != password.text
                  ? 'Паролі не збігаються'
                  : Validators.requiredText(value),
              password: true,
            ),
          if (page == AuthPage.login) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: busy ? null : () => navigate(AuthPage.recovery),
                child: const Text('Забули пароль?'),
              ),
            ),
            DiaryButton(label: 'Увійти', onPressed: busy ? null : submit),
            const SizedBox(height: 12),
            TextButton(
              onPressed: busy ? null : () => navigate(AuthPage.register),
              child: const Text('Зареєструватися'),
            ),
          ],
          if (page == AuthPage.register)
            DiaryButton(
              label: 'Зареєструватися',
              onPressed: busy ? null : submit,
            ),
          if (page == AuthPage.recovery) ...[
            DiaryButton(
              label: 'Надіслати інструкції',
              onPressed: busy ? null : submit,
            ),
            if (sent) ...[
              const SizedBox(height: 20),
              const DiaryCard(
                child: Text(
                  'Якщо обліковий запис із такою поштою існує, інструкцію для відновлення пароля надіслано.',
                ),
              ),
            ],
          ],
          if (busy)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (page != AuthPage.login)
            TextButton(
              onPressed: busy ? null : () => navigate(AuthPage.login),
              child: const Text('Повернутися до входу'),
            ),
        ],
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: constraints.maxWidth >= 850
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(32),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primaryContainer,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Щоденник\nвелосипедиста',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineLarge,
                                    ),
                                    const SizedBox(height: 32),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.asset(
                                        'assets/images/trip.png',
                                        height: 280,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    const SizedBox(height: 24),
                                    const Text(
                                      'Поїздки, які хочеться пам’ятати',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 64),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 24),
                                child: form,
                              ),
                            ),
                          ],
                        )
                      : ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: form,
                        ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

import '../diary/diary_widgets.dart';
import '../../core/media/cloud_photo.dart';
import '../../core/media/media_state.dart';
import '../../core/settings/settings_state.dart';

import 'package:provider/provider.dart';

import '../../features/auth/state/auth_state.dart';

import 'package:flutter/material.dart';

import '../../core/widgets/diary_widgets.dart';
import '../../core/validation/validators.dart';
import '../../core/services/monitoring.dart';
import '../auth/data/auth_repository.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.repository});
  final AuthRepository repository;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final formKey = GlobalKey<FormState>();
  final Set<String> _uploaded = {};
  MediaState? _uploadState;
  late final name = TextEditingController(
    text: context.read<AuthState>().user?.displayName,
  );
  late String? photoUrl = context.read<AuthState>().user?.photoURL;
  bool get busy => context.read<AuthState>().busy;
  String? message;
  bool failed = false;

  @override
  void dispose() {
    name.dispose();
    _uploadState?.cleanup?.release(_uploaded);
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !formKey.currentState!.validate()) return;
    setState(() {
      message = null;
    });
    try {
      final oldPhoto = context.read<AuthState>().user?.photoURL;
      await context.read<MediaState?>()?.cleanup?.track([?oldPhoto]);
      if (!mounted) return;
      await context.read<AuthState>().updateProfile(
        name: name.text,
        photoUrl: photoUrl,
      );
      if (mounted) {
        setState(() {
          message = 'Профіль збережено';
          failed = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          message = AuthRepository.errorMessage(e);
          failed = true;
        });
      }
    }
  }

  Future<void> logout() async {
    if (busy) return;
    setState(() {
      message = null;
    });
    try {
      await context.read<AuthState>().signOut();
    } catch (e) {
      if (mounted) {
        setState(() {
          message = AuthRepository.errorMessage(e);
          failed = true;
        });
      }
    }
  }

  Future<void> choosePhoto() async {
    final media = context.read<MediaState?>();
    if (media != null) {
      _uploadState = media;
      final url = await media.pickAndUpload();
      if (url != null) {
        _uploaded.add(url);
        if (!mounted) media.cleanup?.release([url]);
      }
      if (!mounted) return;
      setState(() {
        if (url != null) photoUrl = url;
        message = media.error;
        failed = media.error != null;
      });
      return;
    }
    final result = await showDialog<String>(
      context: context,
      builder: (_) => PhotoUrlDialog(initialUrl: photoUrl),
    );
    if (result != null && mounted) {
      setState(() {
        photoUrl = result;
        message = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AuthState>();
    final media = context.watch<MediaState?>();
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (media?.busy ?? false) const LinearProgressIndicator(),
          Text('Мій профіль', style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 32),
          Wrap(
            spacing: 24,
            runSpacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ClipOval(
                child: photoUrl == null
                    ? const CircleAvatar(
                        radius: 48,
                        child: Icon(Icons.person, size: 48),
                      )
                    : CloudPhoto(
                        photoUrl!,
                        width: 96,
                        height: 96,
                        fit: BoxFit.cover,
                      ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DiaryButton(
                    label: 'Додати / замінити фото',
                    secondary: true,
                    onPressed: busy || (media?.busy ?? false)
                        ? null
                        : choosePhoto,
                  ),
                  TextButton(
                    onPressed:
                        busy || (media?.busy ?? false) || photoUrl == null
                        ? null
                        : () async {
                            if (await confirmDelete(context, 'фото профілю') &&
                                mounted) {
                              setState(() {
                                photoUrl = null;
                                message = null;
                              });
                            }
                          },
                    child: const Text('Видалити фото'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 32),
          DiaryField(
            label: 'Ім’я',
            controller: name,
            validator: Validators.requiredText,
            enabled: !busy,
          ),
          SelectableText(
            'Електронна пошта для входу: ${context.watch<AuthState>().user?.email ?? ''}',
          ),
          const SizedBox(height: 28),
          Wrap(
            spacing: 16,
            runSpacing: 12,
            children: [
              DiaryButton(
                label: 'Зберегти зміни',
                onPressed: busy || (media?.busy ?? false) ? null : save,
              ),
              DiaryButton(
                label: 'Змінити пароль',
                secondary: true,
                onPressed: busy
                    ? null
                    : () async {
                        Monitoring.screen('change_password');
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ChangePasswordScreen(
                              repository: widget.repository,
                            ),
                          ),
                        );
                        Monitoring.screen('profile');
                      },
              ),
            ],
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            ),
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                message!,
                style: TextStyle(
                  color: failed
                      ? Theme.of(context).colorScheme.error
                      : Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          const SizedBox(height: 20),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Темна тема'),
            value: context.watch<SettingsState>().dark,
            onChanged: context.watch<SettingsState>().saving
                ? null
                : (value) async {
                    final settings = context.read<SettingsState>();
                    await settings.setDark(value);
                    if (context.mounted && settings.error != null) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(settings.error!)));
                    }
                  },
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: busy ? null : logout,
            child: const Text('Вийти з облікового запису'),
          ),
        ],
      ),
    );
  }
}

class PhotoUrlDialog extends StatefulWidget {
  const PhotoUrlDialog({super.key, this.initialUrl});
  final String? initialUrl;
  @override
  State<PhotoUrlDialog> createState() => _PhotoUrlDialogState();
}

class _PhotoUrlDialogState extends State<PhotoUrlDialog> {
  final formKey = GlobalKey<FormState>();

  late final url = TextEditingController(text: widget.initialUrl);
  String? preview;
  bool loaded = false;
  @override
  void dispose() {
    url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Фото профілю'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: url,
                validator: Validators.httpsUrl,
                decoration: const InputDecoration(
                  labelText: 'HTTPS-посилання на фото',
                ),
                onChanged: (_) => setState(() {
                  preview = null;
                  loaded = false;
                }),
              ),
              TextButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    setState(() {
                      preview = url.text.trim();
                      loaded = false;
                    });
                  }
                },
                child: const Text('Переглянути фото'),
              ),
              if (preview != null)
                Image.network(
                  preview!,
                  key: ValueKey(preview),
                  height: 160,
                  width: 160,
                  fit: BoxFit.cover,
                  frameBuilder: (context, child, frame, synchronous) {
                    if ((frame != null || synchronous) && !loaded) {
                      final checkedUrl = preview;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && preview == checkedUrl) {
                          setState(() => loaded = true);
                        }
                      });
                    }
                    return child;
                  },
                  loadingBuilder: (_, child, progress) => progress == null
                      ? child
                      : const CircularProgressIndicator(),
                  errorBuilder: (_, error, stack) => const Text(
                    'Не вдалося завантажити фото. Перевірте посилання та інтернет.',
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Скасувати'),
      ),
      FilledButton(
        onPressed: loaded && preview == url.text.trim()
            ? () => Navigator.pop(context, preview)
            : null,
        child: const Text('Вибрати'),
      ),
    ],
  );
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.repository});
  final AuthRepository repository;
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final formKey = GlobalKey<FormState>();

  final current = TextEditingController();
  final next = TextEditingController();
  final repeat = TextEditingController();
  bool get busy => context.read<AuthState>().busy;
  String? error;
  @override
  void dispose() {
    current.dispose();
    next.dispose();
    repeat.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !formKey.currentState!.validate()) return;
    setState(() {
      error = null;
    });
    try {
      await context.read<AuthState>().changePassword(
        currentPassword: current.text,
        newPassword: next.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Пароль змінено')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = AuthRepository.errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AuthState>();
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Зміна пароля')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Form(
                key: formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DiaryField(
                      label: 'Поточний пароль',
                      controller: current,
                      password: true,
                      enabled: !busy,
                      validator: Validators.requiredText,
                    ),
                    DiaryField(
                      label: 'Новий пароль',
                      controller: next,
                      password: true,
                      enabled: !busy,
                      validator: (value) {
                        final error = Validators.password(value);
                        if (error != null) return error;
                        return value == current.text
                            ? 'Новий пароль має відрізнятися від поточного'
                            : null;
                      },
                    ),
                    DiaryField(
                      label: 'Повторіть новий пароль',
                      controller: repeat,
                      password: true,
                      enabled: !busy,
                      validator: (value) => value != next.text
                          ? 'Паролі не збігаються'
                          : Validators.requiredText(value),
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    if (busy) const Center(child: CircularProgressIndicator()),
                    DiaryButton(
                      label: 'Змінити пароль',
                      onPressed: busy ? null : submit,
                    ),
                    TextButton(
                      onPressed: busy ? null : () => Navigator.pop(context),
                      child: const Text('Скасувати'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

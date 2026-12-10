import '../../core/media/cloud_photo.dart';

import 'package:provider/provider.dart';

import 'state/diary_state.dart';

import 'package:flutter/material.dart';

Widget diaryPhoto(String source, {double height = 200}) {
  Widget failure(BuildContext context, Object error, StackTrace? stack) =>
      SizedBox(
        height: height,
        child: const Center(child: Text('Не вдалося завантажити фото')),
      );
  return source.startsWith('assets/')
      ? Image.asset(
          source,
          height: height,
          fit: BoxFit.contain,
          errorBuilder: failure,
        )
      : CloudPhoto(source, height: height);
}

Future<bool> confirmDelete(BuildContext context, String name) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Підтвердження видалення'),
        content: Text('Видалити «$name»?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Скасувати'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Видалити'),
          ),
        ],
      ),
    ) ??
    false;

class DetailPage extends StatelessWidget {
  const DetailPage({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [const SyncStatus(), ...children],
          ),
        ),
      ),
    ),
  );
}

Future<void> openDiaryPage(BuildContext context, Widget page) {
  final state = context.read<DiaryState>();
  return Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider.value(value: state, child: page),
    ),
  );
}

class SyncStatus extends StatelessWidget {
  const SyncStatus({super.key});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<DiaryState>();
    if (state.pendingCount == 0 && state.syncError == null) {
      return const SizedBox.shrink();
    }
    return Material(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: ListTile(
        leading: const Icon(Icons.cloud_upload_outlined),
        title: Text('Очікує синхронізації: ${state.pendingCount}'),
        subtitle: Text(state.syncError ?? 'Зміни збережено на цьому пристрої.'),
        trailing: IconButton(
          tooltip: 'Повторити синхронізацію',
          onPressed: state.retrySync,
          icon: const Icon(Icons.refresh),
        ),
      ),
    );
  }
}

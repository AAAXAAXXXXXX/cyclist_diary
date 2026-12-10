import '../../core/media/media_state.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/validation/validators.dart';
import 'data/diary_models.dart';
import 'state/diary_state.dart';
import 'diary_widgets.dart';

enum EntryKind { bike, ride, service }

/// Спільна форма використовує однакові правила для створення і редагування.
class EntryForm extends StatefulWidget {
  const EntryForm({
    super.key,
    required this.kind,
    this.bicycle,
    this.ride,
    this.service,
  });
  final EntryKind kind;
  final Bicycle? bicycle;
  final Ride? ride;
  final ServiceEntry? service;
  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  final formKey = GlobalKey<FormState>();
  final Set<String> _uploaded = {};
  MediaState? _uploadState;
  late final name = TextEditingController(
    text: widget.bicycle?.name ?? widget.ride?.name ?? widget.service?.work,
  );
  late final model = TextEditingController(text: widget.bicycle?.model);
  late final distance = TextEditingController(
    text: (widget.ride?.distance ?? widget.service?.mileage)?.toString(),
  );
  late final hours = TextEditingController(text: '${widget.ride?.hours ?? 0}');
  late final minutes = TextEditingController(
    text: '${widget.ride?.minutes ?? 0}',
  );
  late final notes = TextEditingController(
    text: widget.ride?.notes ?? widget.service?.notes,
  );
  late final cost = TextEditingController(text: widget.service?.cost ?? '0.00');
  late final photo = TextEditingController(text: widget.bicycle?.photo);
  final photoInput = TextEditingController();
  late final photos = [...?widget.ride?.photos];
  late DateTime date =
      widget.ride?.date ?? widget.service?.date ?? DateTime.now();
  late BikeCondition condition =
      widget.bicycle?.condition ?? BikeCondition.ready;
  String? bikeId;
  String? error;
  bool get isBike => widget.kind == EntryKind.bike;
  bool get isRide => widget.kind == EntryKind.ride;
  bool get editing =>
      widget.bicycle != null || widget.ride != null || widget.service != null;
  @override
  void initState() {
    super.initState();
    final bikes = context.read<DiaryState>().bikes;
    bikeId =
        widget.ride?.bikeId ??
        widget.service?.bikeId ??
        (bikes.isEmpty ? null : bikes.first.id);
  }

  @override
  void dispose() {
    for (final c in [
      name,
      model,
      distance,
      hours,
      minutes,
      notes,
      cost,
      photo,
      photoInput,
    ]) {
      c.dispose();
    }
    _uploadState?.cleanup?.release(_uploaded);
    super.dispose();
  }

  String? number(String? text, {bool positive = false}) {
    final value = double.tryParse((text ?? '').replaceAll(',', '.'));
    return value == null ||
            !value.isFinite ||
            value < 0 ||
            (positive && value == 0)
        ? (positive ? 'Введіть число більше нуля' : 'Введіть невід’ємне число')
        : null;
  }

  Widget field(
    String label,
    TextEditingController controller, {
    String? Function(String?)? validator,
    int lines = 1,
    bool numeric = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      maxLines: lines,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(labelText: label),
      validator: validator,
    ),
  );
  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    final state = context.read<DiaryState>();
    try {
      if (isBike) {
        await state.saveBike(
          Bicycle(
            id: widget.bicycle?.id ?? state.newId(),
            name: name.text.trim(),
            model: model.text.trim(),
            condition: condition,
            photo: photo.text.trim().isEmpty ? null : photo.text.trim(),
          ),
        );
      } else if (isRide) {
        await state.saveRide(
          Ride(
            id: widget.ride?.id ?? state.newId(),
            bikeId: bikeId!,
            name: name.text.trim(),
            date: date,
            distance: double.parse(distance.text.replaceAll(',', '.')),
            hours: int.parse(hours.text),
            minutes: int.parse(minutes.text),
            notes: notes.text.trim(),
            photos: photos,
          ),
        );
      } else {
        final parts = cost.text.replaceAll(',', '.').split('.');
        final cents =
            int.parse(parts[0]) * 100 +
            int.parse(parts.length == 1 ? '0' : parts[1].padRight(2, '0'));
        await state.saveService(
          ServiceEntry(
            id: widget.service?.id ?? state.newId(),
            bikeId: bikeId!,
            date: date,
            work: name.text.trim(),
            mileage: double.parse(distance.text.replaceAll(',', '.')),
            costCents: cents,
            notes: notes.text.trim(),
          ),
        );
      }
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            state.pendingCount > 0
                ? 'Збережено на пристрої. Очікує синхронізації.'
                : 'Зміни збережено',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(
        () =>
            error = state.error ?? 'Не вдалося зберегти запис. Перевірте дані.',
      );
    }
  }

  Future<void> uploadPhoto() async {
    final media = context.read<MediaState?>();
    if (media == null || (!isBike && photos.length >= 10)) return;
    _uploadState = media;
    final url = await media.pickAndUpload();
    if (url != null) {
      _uploaded.add(url);
      if (!mounted) media.cleanup?.release([url]);
    }
    if (!mounted) return;
    setState(() {
      error = media.error;
      if (url != null) {
        if (isBike) {
          photo.text = url;
        } else {
          photos.add(url);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<DiaryState>();
    final media = context.watch<MediaState?>();
    final title = isBike
        ? 'велосипеда'
        : isRide
        ? 'поїздки'
        : 'обслуговування';
    return DetailPage(
      title: '${editing ? 'Редагування' : 'Створення'} $title',
      children: [
        if (state.saving || (media?.busy ?? false))
          const LinearProgressIndicator(),
        if ((isBike || isRide) && media != null)
          OutlinedButton.icon(
            onPressed:
                state.saving || media.busy || (isRide && photos.length >= 10)
                ? null
                : uploadPhoto,
            icon: const Icon(Icons.upload_file),
            label: Text(
              media.busy ? 'Завантаження фото…' : 'Вибрати фото з пристрою',
            ),
          ),
        Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              field(
                isBike
                    ? 'Назва велосипеда'
                    : isRide
                    ? 'Назва поїздки'
                    : 'Вид виконаних робіт',
                name,
                validator: Validators.requiredText,
              ),
              if (isBike) ...[
                field('Модель', model, validator: Validators.requiredText),
                DropdownButtonFormField<BikeCondition>(
                  initialValue: condition,
                  decoration: const InputDecoration(
                    labelText: 'Технічний стан',
                  ),
                  items: BikeCondition.values
                      .map(
                        (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                      )
                      .toList(),
                  onChanged: (c) => setState(() => condition = c!),
                ),
                const SizedBox(height: 16),
                field(
                  'HTTPS-посилання на фото (необов’язково)',
                  photo,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? null
                      : Validators.httpsUrl(v),
                ),
                if (photo.text.isNotEmpty) diaryPhoto(photo.text),
              ] else ...[
                DropdownButtonFormField<String>(
                  initialValue: bikeId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Велосипед'),
                  items: state.bikes
                      .map(
                        (b) =>
                            DropdownMenuItem(value: b.id, child: Text(b.name)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => bikeId = v),
                  validator: (v) =>
                      v == null ? 'Спочатку додайте велосипед' : null,
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Дата: ${diaryDate(date)}'),
                  trailing: const Icon(Icons.calendar_month),
                  onTap: () async {
                    final chosen = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (chosen != null && mounted) {
                      setState(() => date = chosen);
                    }
                  },
                ),
                field(
                  isRide ? 'Відстань, км' : 'Пробіг на момент робіт, км',
                  distance,
                  numeric: true,
                  validator: (v) => number(v, positive: isRide),
                ),
                if (isRide) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: field(
                          'Години',
                          hours,
                          numeric: true,
                          validator: (v) =>
                              int.tryParse(v ?? '') == null || int.parse(v!) < 0
                              ? 'Ціле число від 0'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: field(
                          'Хвилини',
                          minutes,
                          numeric: true,
                          validator: (v) {
                            final m = int.tryParse(v ?? '');
                            if (m == null || m < 0 || m > 59) {
                              return 'Від 0 до 59';
                            }
                            if ((int.tryParse(hours.text) ?? 0) * 60 + m == 0) {
                              return 'Тривалість має бути > 0';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  field('Щоденниковий запис', notes, lines: 3),
                  Text(
                    'Фотографії (${photos.length}/10)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final src in photos)
                        SizedBox(
                          width: 160,
                          child: Column(
                            children: [
                              diaryPhoto(src, height: 100),
                              TextButton(
                                onPressed: () async {
                                  if (await confirmDelete(context, 'фото') &&
                                      mounted) {
                                    setState(() => photos.remove(src));
                                  }
                                },
                                child: const Text('Видалити фото'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: photoInput,
                    decoration: const InputDecoration(
                      labelText: 'HTTPS-посилання на нове фото',
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: photos.length >= 10
                          ? null
                          : () {
                              final message = Validators.httpsUrl(
                                photoInput.text,
                              );
                              setState(() {
                                error = message;
                                if (message == null) {
                                  photos.add(photoInput.text.trim());
                                  photoInput.clear();
                                }
                              });
                            },
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: const Text('Додати фото'),
                    ),
                  ),
                ] else ...[
                  field(
                    'Вартість, USD',
                    cost,
                    numeric: true,
                    validator: (v) =>
                        RegExp(r'^\d+([.,]\d{1,2})?$').hasMatch(v ?? '')
                        ? null
                        : 'Невід’ємна сума, до 2 знаків після коми',
                  ),
                  field('Примітка', notes, lines: 3),
                ],
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  FilledButton(
                    onPressed: state.saving || (media?.busy ?? false)
                        ? null
                        : save,
                    child: const Text('Зберегти'),
                  ),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Скасувати'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

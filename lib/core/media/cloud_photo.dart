import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'media_config.dart';
import 'media_state.dart';

/// Приватна адреса перетворюється на короткочасне посилання лише для показу.
class CloudPhoto extends StatefulWidget {
  const CloudPhoto(
    this.source, {
    super.key,
    this.height = 200,
    this.width,
    this.fit = BoxFit.contain,
  });
  final String source;
  final double height;
  final double? width;
  final BoxFit fit;
  @override
  State<CloudPhoto> createState() => _CloudPhotoState();
}

class _CloudPhotoState extends State<CloudPhoto> {
  Future<String>? _url;
  String? _source;
  MediaState? _media;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(CloudPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    _resolve();
  }

  void _resolve() {
    final media = context.read<MediaState?>();
    if (_source == widget.source && identical(_media, media)) return;
    _source = widget.source;
    _media = media;
    final private = widget.source.startsWith(
      '${MediaConfig.url}/storage/v1/object/authenticated/',
    );
    _url = private
        ? media?.repository.signedUrl(widget.source) ??
              Future.error(StateError('Потрібен вхід'))
        : Future.value(widget.source);
  }

  Widget _failure() => const Center(child: Icon(Icons.broken_image_outlined));
  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    width: widget.width,
    child: FutureBuilder<String>(
      future: _url,
      builder: (context, snapshot) {
        if (snapshot.hasError) return _failure();
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return Image.network(
          snapshot.data!,
          fit: widget.fit,
          errorBuilder: (_, error, stack) => _failure(),
        );
      },
    ),
  );
}

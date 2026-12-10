import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'media_config.dart';

/// Приватні фото: у моделях зберігаємо постійну адресу, для показу — тимчасову.
class MediaRepository {
  MediaRepository({required this.uid, required this.token, http.Client? client})
    : _client = client ?? http.Client();

  final String uid;
  final Future<String?> Function() token;
  final http.Client _client;

  Future<Map<String, String>> _headers() async {
    final jwt = await token();
    if (jwt == null || jwt.isEmpty) {
      throw StateError('Увійдіть до облікового запису для роботи з фото.');
    }
    return {
      'apikey': MediaConfig.publishableKey,
      'Authorization': 'Bearer $jwt',
    };
  }

  static String imageType(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
      throw ArgumentError('Фото має бути непорожнім і не перевищувати 10 МБ.');
    }
    if (bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255) {
      return 'jpeg';
    }
    const png = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length >= 8 &&
        List.generate(8, (i) => bytes[i] == png[i]).every((v) => v)) {
      return 'png';
    }
    throw ArgumentError('Виберіть фотографію JPEG або PNG.');
  }

  String _path(String url) {
    final uri = Uri.parse(url);
    final base = Uri.parse(MediaConfig.url);
    final prefix =
        '/storage/v1/object/authenticated/${MediaConfig.bucket}/$uid/';
    if (uri.scheme != 'https' ||
        uri.host != base.host ||
        uri.hasPort ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.userInfo.isNotEmpty ||
        !uri.path.startsWith(prefix)) {
      throw ArgumentError('Ця фотографія не належить поточному користувачу.');
    }
    final file = uri.path.substring(prefix.length);
    if (!RegExp(r'^[a-f0-9]{32}\.(jpeg|png)$').hasMatch(file)) {
      throw ArgumentError('Некоректна адреса фотографії.');
    }
    return '$uid/$file';
  }

  void _check(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Не вдалося виконати операцію з фото (${response.statusCode}). '
        'Перевірте з’єднання та права доступу.',
      );
    }
  }

  Future<String> upload(Uint8List bytes) async {
    final type = imageType(bytes);
    final random = Random.secure();
    final id = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final path = '$uid/$id.$type';
    final headers = await _headers();
    final response = await _client
        .post(
          Uri.parse(
            '${MediaConfig.url}/storage/v1/object/${MediaConfig.bucket}/$path',
          ),
          headers: {
            ...headers,
            'Content-Type': 'image/$type',
            'x-upsert': 'false',
          },
          body: bytes,
        )
        .timeout(const Duration(seconds: 60));
    _check(response);
    return '${MediaConfig.url}/storage/v1/object/authenticated/${MediaConfig.bucket}/$path';
  }

  Future<String> signedUrl(String storedUrl) async {
    final path = _path(storedUrl);
    final headers = await _headers();
    final response = await _client
        .post(
          Uri.parse(
            '${MediaConfig.url}/storage/v1/object/sign/${MediaConfig.bucket}/$path',
          ),
          headers: {...headers, 'Content-Type': 'application/json'},
          body: jsonEncode({'expiresIn': 3600}),
        )
        .timeout(const Duration(seconds: 20));
    _check(response);
    final value =
        (jsonDecode(response.body) as Map<String, dynamic>)['signedURL'];
    if (value is! String || !value.startsWith('/object/sign/')) {
      throw StateError('Сховище повернуло некоректне посилання.');
    }
    return '${MediaConfig.url}/storage/v1$value';
  }

  bool owns(String url) {
    try {
      _path(url);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> delete(String url) async {
    final path = _path(url);
    final headers = await _headers();
    final response = await _client
        .delete(
          Uri.parse(
            '${MediaConfig.url}/storage/v1/object/${MediaConfig.bucket}',
          ),
          headers: {...headers, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'prefixes': [path],
          }),
        )
        .timeout(const Duration(seconds: 20));
    _check(response);
  }

  void dispose() => _client.close();
}

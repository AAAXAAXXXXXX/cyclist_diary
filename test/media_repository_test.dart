import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cyclist_diary/core/media/media_config.dart';
import 'package:cyclist_diary/core/media/media_repository.dart';

void main() {
  test('Відхиляє сторонню адресу до надсилання токена', () async {
    var tokenReads = 0;
    final repository = MediaRepository(
      uid: 'alice',
      token: () async {
        tokenReads++;
        return 'private-token';
      },
      client: MockClient((_) async => fail('Запит не має виконуватися')),
    );
    await expectLater(
      repository.signedUrl('https://example.com/photo.png'),
      throwsArgumentError,
    );
    await expectLater(
      repository.signedUrl(
        '${MediaConfig.url}/storage/v1/object/authenticated/diary-photos/bob/${'a' * 32}.png',
      ),
      throwsArgumentError,
    );
    expect(tokenReads, 0);
    repository.dispose();
  });

  test(
    'Завантажує в папку користувача з авторизацією та повертає постійну адресу',
    () async {
      final repository = MediaRepository(
        uid: 'alice',
        token: () async => 'firebase-token',
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.host, Uri.parse(MediaConfig.url).host);
          expect(
            request.url.path,
            startsWith('/storage/v1/object/diary-photos/alice/'),
          );
          expect(request.headers['Authorization'], 'Bearer firebase-token');
          expect(request.headers['Content-Type'], 'image/png');
          return http.Response('{}', 200);
        }),
      );
      final url = await repository.upload(
        Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
      );
      expect(url, contains('/object/authenticated/diary-photos/alice/'));
      repository.dispose();
    },
  );

  test('Порожній файл та неправильний формат не надсилаються', () {
    expect(() => MediaRepository.imageType(Uint8List(0)), throwsArgumentError);
    expect(
      () => MediaRepository.imageType(Uint8List.fromList([1, 2, 3])),
      throwsArgumentError,
    );
    expect(
      () => MediaRepository.imageType(Uint8List(10 * 1024 * 1024 + 1)),
      throwsArgumentError,
    );
  });
}

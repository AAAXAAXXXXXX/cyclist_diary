import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cyclist_diary/core/media/media_cleanup.dart';
import 'package:cyclist_diary/core/media/media_repository.dart';
import 'package:cyclist_diary/core/media/media_config.dart';

class Store implements MediaCleanupStore {
  List<String> urls = [];
  String? local;
  @override
  Future<List<String>?> getStringList(String key) async => List.of(urls);
  @override
  Future<void> setStringList(String key, List<String> v) async {
    urls = List.of(v);
  }

  @override
  Future<String?> getString(String key) async => local;
}

void main() {
  final url =
      '${MediaConfig.url}/storage/v1/object/authenticated/diary-photos/alice/${'a' * 32}.png';
  test('Cleanup protects shared, unsynced and active photos; retries failed DELETE', () async {
    final store = Store();
    final used = <String>{url};
    var fail = false;
    var deletes = 0;
    final repository = MediaRepository(
      uid: 'alice',
      token: () async => 'token',
      client: MockClient((r) async {
        expect(r.method, 'DELETE');
        expect(jsonDecode(r.body)['prefixes'], ['alice/${'a' * 32}.png']);
        expect(r.headers['Authorization'], 'Bearer token');
        deletes++;
        return http.Response('{}', fail ? 503 : 200);
      }),
    );
    final cleanup = MediaCleanup(
      repository,
      () async => Set.of(used),
      preferences: store,
    );
    await cleanup.track([url]);
    await cleanup.run();
    expect(deletes, 0);
    used.clear();
    store.local = jsonEncode({
      'queue': [url],
    });
    await cleanup.run();
    expect(deletes, 0);
    store.local = null;
    await cleanup.track([url], hold: true);
    await cleanup.run();
    expect(deletes, 0);
    fail = true;
    cleanup.release([url]);
    await cleanup.run();
    expect(store.urls, [url]);
    expect(cleanup.error, isNotNull);
    fail = false;
    await cleanup.run();
    expect(store.urls, isEmpty);
    cleanup.dispose();
    repository.dispose();
  });
  test('Unavailable reference lookup never deletes a file', () async {
    final store = Store();
    final repository = MediaRepository(
      uid: 'alice',
      token: () async => 'token',
      client: MockClient((_) async => fail('No DELETE expected')),
    );
    final cleanup = MediaCleanup(
      repository,
      () async => throw StateError('offline'),
      preferences: store,
    );
    await cleanup.track([url]);
    await cleanup.run();
    expect(store.urls, [url]);
    cleanup.dispose();
    repository.dispose();
  });
}

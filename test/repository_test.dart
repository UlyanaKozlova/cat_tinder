import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cat_tinder/config.dart';
import 'package:cat_tinder/data/cat_repository.dart';
import 'package:cat_tinder/models/breed.dart';
import 'package:cat_tinder/models/cat.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

const config = CatApiConfig(
  apiKey: 'test-only-value',
  baseUrl: 'https://api.test/custom/v1/',
);

Matcher failure(CatApiFailure kind) =>
    isA<CatApiException>().having((error) => error.kind, 'kind', kind);

void main() {
  test(
    'API-shaped image data can omit optional weight and include history',
    () {
      final data =
          jsonDecode(
                File(
                  'test/fixtures/image_with_optional_fields.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final cat = Cat.fromJson(data);
      expect(cat.breed.name, 'Abyssinian');
      expect(
        cat.breed.facts.singleWhere((fact) => fact.label == 'Рост').value,
        '25-30 см',
      );
      expect(
        cat.breed.facts
            .singleWhere((fact) => fact.label == 'Рост (дюймы)')
            .value,
        '10-12',
      );
      expect(cat.breed.summary.last.value, 'Не указано');
      expect(
        cat.breed.facts.any((fact) => fact.label == 'История породы'),
        isTrue,
      );
      expect(
        cat.breed.facts.any((fact) => fact.label == 'species_id'),
        isFalse,
      );
    },
  );

  test(
    'cat and breed requests use the configured base URL and API key',
    () async {
      final paths = <String>[];
      final client = MockClient((request) async {
        paths.add(request.url.path);
        expect(request.url.host, 'api.test');
        expect(request.headers['x-api-key'], 'test-only-value');
        expect(request.followRedirects, isFalse);
        if (request.url.path.endsWith('images/search')) {
          expect(request.url.queryParameters['has_breeds'], '1');
          return http.Response(jsonEncode([catJson()]), 200);
        }
        return http.Response(jsonEncode([breedJson()]), 200);
      });
      addTearDown(client.close);
      final repo = HttpCatRepository(client: client, config: config);
      final cat = await repo.loadCat();
      final breeds = await repo.loadBreeds();
      expect(cat.id, 'cat-a');
      expect(cat.imageUrl, 'https://images.test/a.png');
      expect(cat.breed.id, breeds.single.id);
      expect(paths, ['/custom/v1/images/search', '/custom/v1/breeds']);
    },
  );

  for (final entry in {
    'empty response': '[]',
    'wrong root': '{}',
    'invalid JSON': '[{',
    'missing breed': jsonEncode([
      {'id': 'cat', 'url': 'https://images.test/a.png', 'breeds': []},
    ]),
    'invalid image URL': jsonEncode([
      {...catJson(), 'url': 'http://images.test/a.png'},
    ]),
  }.entries) {
    test('reports data error for ${entry.key}', () async {
      final client = MockClient((_) async => http.Response(entry.value, 200));
      addTearDown(client.close);
      final repo = HttpCatRepository(client: client, config: config);
      await expectLater(repo.loadCat(), throwsA(failure(CatApiFailure.data)));
    });
  }

  for (final status in [401, 403, 500]) {
    test('reports HTTP $status without attempting JSON parsing', () async {
      final client = MockClient((_) async => http.Response('not JSON', status));
      addTearDown(client.close);
      final repo = HttpCatRepository(client: client, config: config);
      await expectLater(
        repo.loadCat(),
        throwsA(
          failure(status == 500 ? CatApiFailure.server : CatApiFailure.access),
        ),
      );
    });
  }

  test('a public image without breed data offers an API key check', () async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode([
          {'id': 'cat', 'url': 'https://images.test/a.png'},
        ]),
        200,
      ),
    );
    addTearDown(client.close);
    final repo = HttpCatRepository(client: client, config: config);
    await expectLater(
      repo.loadCat(),
      throwsA(
        isA<CatApiException>().having(
          (error) => error.message,
          'message',
          contains('проверьте ключ'),
        ),
      ),
    );
  });

  test('connection error is represented as a network failure', () async {
    final client = MockClient(
      (_) async => throw http.ClientException('offline'),
    );
    addTearDown(client.close);
    final repo = HttpCatRepository(client: client, config: config);
    await expectLater(repo.loadCat(), throwsA(failure(CatApiFailure.network)));
  });

  test('a pending response is bounded by the timeout', () async {
    final pending = Completer<http.Response>();
    final client = MockClient((_) => pending.future);
    addTearDown(client.close);
    final repo = HttpCatRepository(
      client: client,
      config: config,
      timeout: const Duration(milliseconds: 5),
    );
    await expectLater(repo.loadCat(), throwsA(failure(CatApiFailure.timeout)));
    pending.complete(http.Response(jsonEncode([catJson()]), 200));
  });

  test('timeout aborts a stalled response body', () async {
    final body = StreamController<List<int>>();
    addTearDown(body.close);
    Future<void>? cancellation;
    final client = MockClient.streaming((request, _) async {
      if (request is http.Abortable) cancellation = request.abortTrigger;
      return http.StreamedResponse(body.stream, 200);
    });
    addTearDown(client.close);
    final repo = HttpCatRepository(
      client: client,
      config: config,
      timeout: const Duration(milliseconds: 5),
    );
    await expectLater(
      repo.loadBreeds(),
      throwsA(failure(CatApiFailure.timeout)),
    );
    expect(cancellation, isNotNull);
    await expectLater(cancellation, completes);
  });

  test(
    'missing key and insecure base URL fail before sending a request',
    () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response('[]', 200);
      });
      addTearDown(client.close);
      for (final settings in [
        const CatApiConfig(apiKey: ''),
        const CatApiConfig(
          apiKey: 'test-only-value',
          baseUrl: 'http://api.test',
        ),
      ]) {
        final repo = HttpCatRepository(client: client, config: settings);
        await expectLater(
          repo.loadCat(),
          throwsA(failure(CatApiFailure.configuration)),
        );
      }
      expect(calls, 0);
    },
  );

  test('nullable breed fields remain explicit and full facts are retained', () {
    final empty = Breed.fromJson({
      'id': 'a',
      'name': 'Breed a',
      'life_span': '  ',
    });
    expect(empty.summary, hasLength(4));
    expect(empty.summary.every((fact) => fact.value == 'Не указано'), isTrue);
    expect(empty.facts, isEmpty);
    final complete = sampleBreed();
    expect(
      complete.facts.any(
        (fact) => fact.label == 'Ласковость' && fact.value == '4 / 5',
      ),
      isTrue,
    );
    expect(
      complete.facts.any(
        (fact) => fact.label == 'Гипоаллергенность' && fact.value == 'Нет',
      ),
      isTrue,
    );
    expect(complete.summary.last.value, '3 - 5 кг');
  });

  for (final body in ['[]', '{}', '[null]', '[{"id":"a","name":2}]']) {
    test('catalog rejects malformed data: $body', () async {
      final client = MockClient((_) async => http.Response(body, 200));
      addTearDown(client.close);
      final repo = HttpCatRepository(client: client, config: config);
      await expectLater(
        repo.loadBreeds(),
        throwsA(failure(CatApiFailure.data)),
      );
    });
  }
}

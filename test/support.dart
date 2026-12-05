import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cat_tinder/data/cat_repository.dart';
import 'package:cat_tinder/models/breed.dart';
import 'package:cat_tinder/models/cat.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> breedJson([String id = 'a']) => {
  'id': id,
  'name': 'Breed $id',
  'description': 'Description $id',
  'temperament': 'Friendly, Active',
  'origin': 'Country $id',
  'life_span': '12 - 15',
  'weight': {'metric': '3 - 5', 'imperial': '7 - 11'},
  'affection_level': 4,
  'hypoallergenic': 0,
};

Map<String, Object?> catJson([String id = 'a']) => {
  'id': 'cat-$id',
  'url': 'https://images.test/$id.png',
  'breeds': [breedJson(id)],
};

Cat sampleCat([String id = 'a']) => Cat.fromJson(catJson(id));
Breed sampleBreed([String id = 'a']) => Breed.fromJson(breedJson(id));

class PendingRepository implements CatRepository {
  final cats = <Completer<Cat>>[];
  final breeds = <Completer<List<Breed>>>[];

  @override
  Future<Cat> loadCat() {
    final request = Completer<Cat>();
    cats.add(request);
    return request.future;
  }

  @override
  Future<List<Breed>> loadBreeds() {
    final request = Completer<List<Breed>>();
    breeds.add(request);
    return request.future;
  }
}

class ImmediateRepository implements CatRepository {
  int catCalls = 0;

  @override
  Future<Cat> loadCat() async =>
      sampleCat(String.fromCharCode(97 + catCalls++));

  @override
  Future<List<Breed>> loadBreeds() async => [sampleBreed()];
}

class ImageClient extends Fake implements HttpClient {
  bool fail = false;
  int requests = 0;
  Future<void>? waitForHeaders;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requests++;
    final pending = waitForHeaders;
    if (pending != null) await pending;
    return _ImageRequest(fail);
  }
}

class _ImageRequest extends Fake implements HttpClientRequest {
  _ImageRequest(this.fail);

  final bool fail;

  @override
  Future<HttpClientResponse> close() async => _ImageResponse(fail);
}

class _ImageResponse extends Stream<List<int>> implements HttpClientResponse {
  _ImageResponse(this.fail);

  final bool fail;
  static final _pixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGOoDL3xHwAFlwKm4SMfywAAAABJRU5ErkJggg==',
  );

  @override
  int get statusCode => fail ? 404 : 200;

  @override
  int get contentLength => fail ? 0 : _pixel.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(fail ? <int>[] : _pixel).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

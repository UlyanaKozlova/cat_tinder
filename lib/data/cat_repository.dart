import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/breed.dart';
import '../models/cat.dart';

abstract interface class CatRepository {
  Future<Cat> loadCat();
  Future<List<Breed>> loadBreeds();
}

enum CatApiFailure { configuration, access, network, timeout, server, data }

class CatApiException implements Exception {
  const CatApiException(this.kind, this.message);

  final CatApiFailure kind;
  final String message;

  @override
  String toString() => message;
}

class HttpCatRepository implements CatRepository {
  HttpCatRepository({
    required http.Client client,
    required CatApiConfig config,
    this.timeout = networkTimeout,
  }) : _client = client,
       _config = config;

  final http.Client _client;
  final CatApiConfig _config;
  final Duration timeout;

  static const _invalidData = CatApiException(
    CatApiFailure.data,
    'Не удалось прочитать данные о котах. Попробуйте ещё раз.',
  );

  @override
  Future<Cat> loadCat() async {
    final data = await _get('images/search', {'has_breeds': '1', 'limit': '1'});
    if (data is! List || data.isEmpty || data.first is! Map<String, dynamic>) {
      throw _invalidData;
    }
    try {
      return Cat.fromJson(data.first as Map<String, dynamic>);
    } on FormatException {
      throw const CatApiException(
        CatApiFailure.data,
        'Не удалось получить фото и породу кота. Повторите запрос. '
        'Если ошибка повторится, проверьте ключ TheCatAPI.',
      );
    }
  }

  @override
  Future<List<Breed>> loadBreeds() async {
    final data = await _get('breeds');
    if (data is! List || data.isEmpty) throw _invalidData;
    try {
      return List.unmodifiable(
        data.map((item) {
          if (item is! Map<String, dynamic>) throw _invalidData;
          return Breed.fromJson(item);
        }),
      );
    } on FormatException {
      throw _invalidData;
    }
  }

  Future<Object?> _get(String path, [Map<String, String>? query]) async {
    if (_config.apiKey.trim().isEmpty) {
      throw const CatApiException(
        CatApiFailure.configuration,
        'Добавьте ключ TheCatAPI в конфигурацию запуска приложения.',
      );
    }
    final base = Uri.tryParse(_config.baseUrl);
    if (base == null ||
        base.scheme != 'https' ||
        base.host.isEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        base.userInfo.isNotEmpty) {
      throw const CatApiException(
        CatApiFailure.configuration,
        'Проверьте HTTPS-адрес API в конфигурации запуска.',
      );
    }
    final uri = base.replace(
      path: '${base.path.replaceFirst(RegExp(r'/+$'), '')}/$path',
      queryParameters: query,
    );
    try {
      final abort = Completer<void>();
      final request =
          http.AbortableRequest('GET', uri, abortTrigger: abort.future)
            ..followRedirects = false
            ..headers.addAll({
              'x-api-key': _config.apiKey.trim(),
              'Accept': 'application/json',
            });
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(
            timeout,
            onTimeout: () {
              abort.complete();
              throw TimeoutException('TheCatAPI', timeout);
            },
          );
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const CatApiException(
          CatApiFailure.access,
          'Не удалось получить доступ к TheCatAPI. Проверьте ключ API.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw const CatApiException(
          CatApiFailure.server,
          'Сервис не вернул данные. Попробуйте ещё раз.',
        );
      }
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on TimeoutException {
      throw const CatApiException(
        CatApiFailure.timeout,
        'Сервер долго не отвечает. Попробуйте ещё раз.',
      );
    } on http.ClientException {
      throw const CatApiException(
        CatApiFailure.network,
        'Не удалось подключиться. Проверьте интернет и повторите.',
      );
    } on FormatException {
      throw _invalidData;
    }
  }
}

String errorMessage(Object? error) => error is CatApiException
    ? error.message
    : 'Не удалось загрузить данные. Попробуйте ещё раз.';

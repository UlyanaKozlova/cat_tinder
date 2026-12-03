import 'dart:async';
import 'dart:convert';
import 'dart:ui' show SemanticsAction;

import 'package:cat_tinder/app.dart';
import 'package:cat_tinder/config.dart';
import 'package:cat_tinder/data/cat_repository.dart';
import 'package:cat_tinder/screens/details_page.dart';
import 'package:cat_tinder/widgets/cat_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

Finder control(String name) => find.byKey(Key(name));
Finder counter(String value) =>
    find.descendant(of: control('like_counter'), matching: find.text(value));

Future<void> start(WidgetTester tester, PendingRepository repo) async {
  await tester.pumpWidget(CatTinderApp(repository: repo));
  repo.cats.single.complete(sampleCat());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

Future<void> finishRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

Future<void> makeVisible(WidgetTester tester, String name) async {
  if (control(name).evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      control(name),
      160,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(control(name));
}

Future<void> tap(WidgetTester tester, String name) async {
  await makeVisible(tester, name);
  await tester.tap(control(name));
  await tester.pump();
}

void main() {
  late ImageClient images;

  void appTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      debugNetworkImageHttpClientProvider = () => images;
      try {
        await body(tester);
      } finally {
        debugNetworkImageHttpClientProvider = null;
      }
    });
  }

  setUp(() {
    images = ImageClient();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  });
  tearDown(() {
    debugNetworkImageHttpClientProvider = null;
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  });

  appTest('actions expose distinct accessible buttons and a breed label', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = PendingRepository();
      await start(tester, repo);
      void expectAction(String id, String label) {
        final nodes = find.semantics
            .byPredicate((node) => node.identifier == id)
            .evaluate();
        expect(nodes, hasLength(1), reason: id);
        final data = nodes.single.getSemanticsData();
        expect(data.label, label);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
      }

      expectAction('like_button', 'Нравится');
      expectAction('dislike_button', 'Пропустить');
      final breed = find.semantics.byPredicate(
        (n) => n.identifier == 'cat_breed_name',
      );
      expect(breed.evaluate().single.label, 'Breed a');
      await tap(tester, 'like_button');
      repo.cats.last.completeError(
        const CatApiException(CatApiFailure.network, 'Нет сети'),
      );
      await tester.pump();
      expectAction('retry_button', 'Повторить');
    } finally {
      semantics.dispose();
    }
  });

  appTest('a stale button cannot like an unseen next card', (tester) async {
    final repo = ImmediateRepository();
    await tester.pumpWidget(CatTinderApp(repository: repo));
    await tester.pump();
    await makeVisible(tester, 'like_button');
    await tester.tap(control('like_button'));
    await tester.tap(control('like_button'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(repo.catCalls, 2);
    expect(counter('1'), findsOneWidget);
  });

  appTest('fast likes count once; skip keeps the counter', (tester) async {
    final repo = PendingRepository();
    await start(tester, repo);
    await makeVisible(tester, 'like_button');
    await tester.tap(control('like_button'));
    await tester.tap(control('like_button'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(repo.cats, hasLength(2));
    expect(counter('1'), findsOneWidget);
    repo.cats.last.complete(sampleCat('b'));
    await tester.pump();
    await tap(tester, 'dislike_button');
    expect(repo.cats, hasLength(3));
    repo.cats.last.complete(sampleCat('c'));
    await tester.pump();
    expect(counter('1'), findsOneWidget);
    expect(find.text('Breed c'), findsOneWidget);
  });

  appTest('a stale retry cannot request another unseen cat after recovery', (
    tester,
  ) async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return calls == 1
          ? http.Response('unavailable', 500)
          : http.Response(jsonEncode([catJson('b')]), 200);
    });
    addTearDown(client.close);
    final repo = HttpCatRepository(
      client: client,
      config: const CatApiConfig(apiKey: 'test-only-value'),
    );
    await tester.pumpWidget(CatTinderApp(repository: repo));
    await tester.pump();
    await tester.pump();
    await makeVisible(tester, 'retry_button');
    await tester.tap(control('retry_button'));
    await tester.tap(control('retry_button'));
    await tester.pump();
    await tester.pump();
    expect(calls, 2);
    expect(find.text('Breed b'), findsOneWidget);
    expect(counter('0'), findsOneWidget);
  });

  appTest('right swipe likes, left swipe skips', (tester) async {
    final repo = PendingRepository();
    await start(tester, repo);
    await tester.drag(control('cat_card'), const Offset(180, 0));
    await tester.pump(const Duration(milliseconds: 250));
    expect(counter('1'), findsOneWidget);
    expect(repo.cats, hasLength(2));
    repo.cats.last.complete(sampleCat('b'));
    await tester.pump();
    await tester.drag(control('cat_card'), const Offset(-180, 0));
    await tester.pump();
    expect(repo.cats, hasLength(3));
    expect(counter('1'), findsOneWidget);
    repo.cats.last.complete(sampleCat('c'));
    await tester.pump();
  });

  appTest('a stale catalog retry cannot discard the recovered list', (
    tester,
  ) async {
    var catalogCalls = 0;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('images/search')) {
        return http.Response(jsonEncode([catJson()]), 200);
      }
      catalogCalls++;
      return catalogCalls == 1
          ? http.Response('unavailable', 500)
          : http.Response(jsonEncode([breedJson()]), 200);
    });
    addTearDown(client.close);
    final repo = HttpCatRepository(
      client: client,
      config: const CatApiConfig(apiKey: 'test-only-value'),
    );
    await tester.pumpWidget(CatTinderApp(repository: repo));
    await tester.pump();
    await tester.pump();
    await tap(tester, 'breeds_tab');
    await tester.pump();
    expect(
      find.text('Сервис не вернул данные. Попробуйте ещё раз.'),
      findsOneWidget,
    );
    await tester.tap(control('retry_button'));
    await tester.tap(control('retry_button'));
    await tester.pump();
    await tester.pump();
    expect(catalogCalls, 2);
    expect(find.text('Breed a'), findsOneWidget);
    expect(counter('0'), findsOneWidget);
  });

  appTest('an immediate next-cat failure is shown and can recover', (
    tester,
  ) async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return calls == 2
          ? http.Response('unavailable', 500)
          : http.Response(jsonEncode([catJson()]), 200);
    });
    addTearDown(client.close);
    final repo = HttpCatRepository(
      client: client,
      config: const CatApiConfig(apiKey: 'test-only-value'),
    );
    await tester.pumpWidget(CatTinderApp(repository: repo));
    await tester.pump();
    await tester.pump();
    await tap(tester, 'like_button');
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.text('Сервис не вернул данные. Попробуйте ещё раз.'),
      findsOneWidget,
    );
    expect(counter('1'), findsOneWidget);
    await tap(tester, 'retry_button');
    await tester.pump();
    expect(find.text('Breed a'), findsOneWidget);
    expect(counter('1'), findsOneWidget);
    expect(calls, 3);
  });

  appTest('details keep the photo; Back and tabs keep the current cat', (
    tester,
  ) async {
    final repo = PendingRepository();
    await start(tester, repo);
    await tester.tap(find.byType(CatPhoto));
    await finishRoute(tester);
    expect(find.byTooltip('Назад'), findsOneWidget);
    expect(
      tester.widget<CatPhoto>(find.byType(CatPhoto)).url,
      sampleCat().imageUrl,
    );
    expect(find.text('Description a'), findsOneWidget);
    await tester.tap(find.byTooltip('Назад'));
    await finishRoute(tester);
    expect(find.text('Breed a'), findsOneWidget);
    expect(repo.cats, hasLength(1));
    await tap(tester, 'breeds_tab');
    expect(repo.breeds, hasLength(1));
    repo.breeds.single.complete([sampleBreed(), sampleBreed('b')]);
    await tester.pump();
    await tester.tap(find.text('Breed b'));
    await finishRoute(tester);
    expect(find.text('Description b'), findsOneWidget);
    for (final label in [
      'Темперамент',
      'Происхождение',
      'Продолжительность жизни',
      'Вес',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.binding.handlePopRoute();
    await finishRoute(tester);
    await tester.tap(find.text('Коты'));
    await tester.pump();
    expect(find.text('Breed a'), findsOneWidget);
    expect(counter('0'), findsOneWidget);
    await tap(tester, 'breeds_tab');
    expect(repo.breeds, hasLength(1));
    expect(repo.cats, hasLength(1));
  });

  appTest('a consumed photo cannot open details before the next frame', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = PendingRepository();
    await start(tester, repo);
    await tester.tap(control('like_button'));
    await tester.tap(find.byType(CatPhoto));
    repo.cats.last.complete(sampleCat('b'));
    await finishRoute(tester);
    expect(find.text('Знакомимся ближе'), findsNothing);
    expect(find.text('Breed b'), findsOneWidget);
    expect(counter('1'), findsOneWidget);
  });

  appTest('two taps on the photo open only one details route', (tester) async {
    final repo = PendingRepository();
    await start(tester, repo);
    final photoCenter = tester.getCenter(find.byType(CatPhoto));
    await tester.tapAt(photoCenter);
    await tester.tapAt(photoCenter);
    await finishRoute(tester);
    await tester.tap(find.byType(BackButton));
    await finishRoute(tester);
    expect(find.text('Знакомимся ближе'), findsNothing);
    expect(control('cat_card'), findsOneWidget);
    expect(repo.cats, hasLength(1));
  });

  appTest('a catalog failure can be retried without losing the cat or likes', (
    tester,
  ) async {
    final repo = PendingRepository();
    await start(tester, repo);
    await tap(tester, 'like_button');
    repo.cats.last.complete(sampleCat('b'));
    await tester.pump(const Duration(milliseconds: 250));
    await tap(tester, 'breeds_tab');
    repo.breeds.single.completeError(
      const CatApiException(CatApiFailure.server, 'Каталог недоступен'),
    );
    await tester.pump();
    expect(find.text('Каталог недоступен'), findsOneWidget);
    await tap(tester, 'retry_button');
    expect(repo.breeds, hasLength(2));
    repo.breeds.last.complete([sampleBreed()]);
    await tester.pump();
    expect(find.text('Breed a'), findsOneWidget);
    await tester.tap(find.text('Коты'));
    await tester.pump();
    expect(find.text('Breed b'), findsOneWidget);
    expect(counter('1'), findsOneWidget);
    expect(repo.cats, hasLength(2));
  });

  appTest('retry preserves likes and the already loaded catalog', (
    tester,
  ) async {
    final repo = PendingRepository();
    await start(tester, repo);
    await tap(tester, 'breeds_tab');
    repo.breeds.single.complete([sampleBreed()]);
    await tester.pump();
    await tester.tap(find.text('Коты'));
    await tester.pump();
    await tap(tester, 'like_button');
    repo.cats.last.completeError(
      const CatApiException(CatApiFailure.network, 'Нет сети'),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Нет сети'), findsOneWidget);
    expect(counter('1'), findsOneWidget);
    await tap(tester, 'breeds_tab');
    expect(find.text('Breed a'), findsOneWidget);
    expect(repo.breeds, hasLength(1));
    await tester.tap(find.text('Коты'));
    await tester.pump();
    await tap(tester, 'retry_button');
    repo.cats.last.complete(sampleCat('b'));
    await tester.pump();
    expect(find.text('Breed b'), findsOneWidget);
    expect(counter('1'), findsOneWidget);
  });

  appTest('a disposed screen ignores a failed pending request', (tester) async {
    final repo = PendingRepository();
    await tester.pumpWidget(CatTinderApp(repository: repo));
    await tester.pumpWidget(const SizedBox.shrink());
    repo.cats.single.completeError(StateError('late failure'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  appTest('timeout and late response do not overwrite a successful retry', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    var calls = 0;
    final client = MockClient((_) {
      calls++;
      return calls == 1
          ? pending.future
          : Future.value(http.Response(jsonEncode([catJson('b')]), 200));
    });
    addTearDown(client.close);
    final repo = HttpCatRepository(
      client: client,
      config: const CatApiConfig(apiKey: 'test-only-value'),
    );
    await tester.pumpWidget(CatTinderApp(repository: repo));
    await tester.pump(const Duration(seconds: 11));
    expect(
      find.text('Сервер долго не отвечает. Попробуйте ещё раз.'),
      findsOneWidget,
    );
    await tap(tester, 'retry_button');
    await tester.pump();
    expect(find.text('Breed b'), findsOneWidget);
    pending.complete(http.Response(jsonEncode([catJson('a')]), 200));
    await tester.pump();
    expect(find.text('Breed b'), findsOneWidget);
    expect(find.text('Breed a'), findsNothing);
    expect(counter('0'), findsOneWidget);
  });

  appTest('an image error can be retried without changing the cat', (
    tester,
  ) async {
    images.fail = true;
    final repo = PendingRepository();
    await start(tester, repo);
    expect(find.text('Фотография не загрузилась'), findsOneWidget);
    images.fail = false;
    await tap(tester, 'retry_button');
    await tester.runAsync(() async {
      await precacheImage(
        NetworkImage(sampleCat().imageUrl),
        tester.element(find.byType(CatPhoto)),
      );
    });
    await tester.pump();
    expect(find.text('Фотография не загрузилась'), findsNothing);
    expect(repo.cats, hasLength(1));
    expect(counter('0'), findsOneWidget);
  });

  appTest('a photo stalled before its first byte can be retried', (
    tester,
  ) async {
    final pending = Completer<void>();
    images.waitForHeaders = pending.future;
    final repo = PendingRepository();
    await start(tester, repo);
    final progress = find.descendant(
      of: find.byType(CatPhoto),
      matching: find.byType(CircularProgressIndicator),
    );
    expect(
      tester.widget<CircularProgressIndicator>(progress).semanticsLabel,
      'Загрузка фотографии',
    );
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('Фотография долго не загружается'), findsOneWidget);
    images.waitForHeaders = null;
    await tap(tester, 'retry_button');
    await tester.runAsync(() async {
      await precacheImage(
        NetworkImage(sampleCat().imageUrl),
        tester.element(find.byType(CatPhoto)),
      );
    });
    pending.complete();
    await tester.pump();
    expect(find.text('Фотография долго не загружается'), findsNothing);
    final image = find.descendant(
      of: find.byType(CatPhoto),
      matching: find.byType(RawImage),
    );
    expect(tester.widget<RawImage>(image).image, isNotNull);
    expect(repo.cats, hasLength(1));
    expect(counter('0'), findsOneWidget);
  });

  for (final width in [320.0, 800.0]) {
    appTest('content remains usable at ${width.toInt()} x 480', (tester) async {
      tester.view.physicalSize = Size(width, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = PendingRepository();
      await start(tester, repo);
      await tap(tester, 'like_button');
      repo.cats.last.complete(sampleCat('b'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Breed b'), findsOneWidget);
    });
  }

  testWidgets('last breed value scrolls above the system navigation bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: BreedDetailsPage(breed: sampleBreed())),
    );
    await tester.fling(find.byType(ListView), const Offset(0, -900), 1600);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('3 - 5 кг')).bottom,
      lessThanOrEqualTo(432),
    );
  });
}

import 'package:flutter/material.dart';

import '../data/cat_repository.dart';
import '../models/breed.dart';
import '../models/cat.dart';
import '../widgets/cat_photo.dart';
import '../widgets/status_view.dart';
import 'details_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.repository});

  final CatRepository repository;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<Cat> _catFuture;
  Future<List<Breed>>? _breedsFuture;
  Cat? _cat;
  int _likes = 0;
  int _tab = 0;
  int _catRequest = 0;
  bool _busy = true;
  bool _consumed = true;
  bool _breedsBusy = false;
  double _dragDistance = 0;
  int? _dragRequest;

  bool get _canReact => !_busy && !_consumed && _cat != null;

  Future<T> _forBuilder<T>(Future<T> future) {
    // FutureBuilder subscribes during the next frame. Observe errors now;
    // they remain on the same future and are still shown by FutureBuilder.
    future.ignore();
    return future;
  }

  @override
  void initState() {
    super.initState();
    _catFuture = _forBuilder(_fetchCat(++_catRequest));
  }

  @override
  void dispose() {
    _catRequest++;
    super.dispose();
  }

  Future<Cat> _fetchCat(int request) async {
    try {
      final cat = await widget.repository.loadCat();
      if (mounted && request == _catRequest) {
        setState(() {
          _cat = cat;
          _busy = false;
          _consumed = false;
        });
      }
      return cat;
    } catch (error) {
      if (mounted && request == _catRequest) {
        setState(() => _busy = false);
      }
      rethrow;
    }
  }

  void _retryCat(int renderedRequest) {
    if (_busy || renderedRequest != _catRequest) return;
    setState(() {
      _busy = true;
      _catFuture = _forBuilder(_fetchCat(++_catRequest));
    });
  }

  void _react(bool like, int renderedRequest) {
    if (!_canReact || renderedRequest != _catRequest) return;
    setState(() {
      _consumed = true;
      _busy = true;
      if (like) _likes++;
      _catFuture = _forBuilder(_fetchCat(++_catRequest));
    });
  }

  Future<List<Breed>> _fetchBreeds() async {
    try {
      return await widget.repository.loadBreeds();
    } finally {
      if (mounted) setState(() => _breedsBusy = false);
    }
  }

  void _selectTab(int tab) {
    setState(() {
      _tab = tab;
      if (tab == 1 && _breedsFuture == null) {
        _breedsBusy = true;
        _breedsFuture = _forBuilder(_fetchBreeds());
      }
    });
  }

  void _retryBreeds(Future<List<Breed>> renderedFuture) {
    if (_breedsBusy || renderedFuture != _breedsFuture) return;
    setState(() {
      _breedsBusy = true;
      _breedsFuture = _forBuilder(_fetchBreeds());
    });
  }

  void _openCat(Cat cat) {
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => CatDetailsPage(cat: cat)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.asset(
              'assets/branding/icon.png',
              width: 32,
              height: 32,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(width: 9),
          const Flexible(
            child: Text(
              'Кототиндер',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
            ),
          ),
        ],
      ),
      actions: [
        Semantics(
          identifier: 'like_counter',
          key: const Key('like_counter'),
          label: 'Лайков: $_likes',
          excludeSemantics: true,
          child: Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.favorite_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 6),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: animation,
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: Text('$_likes', key: ValueKey(_likes)),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: IndexedStack(
        index: _tab,
        children: [_catsView(context), _breedsView(context)],
      ),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: _selectTab,
      destinations: [
        const NavigationDestination(
          icon: Icon(Icons.pets_outlined),
          selectedIcon: Icon(Icons.pets_rounded),
          label: 'Коты',
        ),
        NavigationDestination(
          icon: Semantics(
            identifier: 'breeds_tab',
            key: const Key('breeds_tab'),
            child: const Icon(Icons.auto_stories_outlined),
          ),
          label: 'Породы',
        ),
      ],
    ),
  );

  Widget _catsView(BuildContext context) {
    final renderedRequest = _catRequest;
    return FutureBuilder<Cat>(
      future: _catFuture,
      builder: (context, snapshot) {
        final canReact =
            snapshot.connectionState == ConnectionState.done &&
            snapshot.hasData &&
            !snapshot.hasError &&
            _canReact;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    'Любовь с первого мяу',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                _catContent(context, snapshot, renderedRequest),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('dislike_button'),
                        onPressed: canReact
                            ? () => _react(false, renderedRequest)
                            : null,
                        icon: const Icon(Icons.close_rounded),
                        label: Semantics(
                          identifier: 'dislike_button',
                          child: const Text('Пропустить'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('like_button'),
                        onPressed: canReact
                            ? () => _react(true, renderedRequest)
                            : null,
                        icon: const Icon(Icons.favorite_rounded),
                        label: Semantics(
                          identifier: 'like_button',
                          child: const Text('Нравится'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Вправо — нравится · Влево — пропустить',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _catContent(
    BuildContext context,
    AsyncSnapshot<Cat> snapshot,
    int renderedRequest,
  ) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const SizedBox(
        height: 330,
        child: Center(
          child: StatusView(message: 'Ищем следующего кота…', loading: true),
        ),
      );
    }
    if (snapshot.hasError || !snapshot.hasData) {
      return StatusView(
        message: errorMessage(snapshot.error),
        onRetry: () => _retryCat(renderedRequest),
      );
    }
    final cat = snapshot.requireData;
    return Semantics(
      identifier: 'cat_card',
      key: const Key('cat_card'),
      child: GestureDetector(
        onHorizontalDragStart: (_) {
          _dragDistance = 0;
          _dragRequest = _canReact && renderedRequest == _catRequest
              ? renderedRequest
              : null;
        },
        onHorizontalDragUpdate: (details) => _dragDistance += details.delta.dx,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          final request = _dragRequest;
          if (request != null &&
              (_dragDistance.abs() >= 72 || velocity.abs() >= 350)) {
            _react(
              (_dragDistance == 0 ? velocity : _dragDistance) > 0,
              request,
            );
          }
          _dragRequest = null;
          _dragDistance = 0;
        },
        onHorizontalDragCancel: () {
          _dragRequest = null;
          _dragDistance = 0;
        },
        child: Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () => _openCat(cat),
                child: LayoutBuilder(
                  builder: (context, constraints) => CatPhoto(
                    url: cat.imageUrl,
                    height: (constraints.maxWidth * .8).clamp(210, 340),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      identifier: 'cat_breed_name',
                      container: true,
                      key: const Key('cat_breed_name'),
                      child: Text(
                        cat.breed.name,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      cat.breed.origin ?? 'Нажми на фото, чтобы узнать больше',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _breedsView(BuildContext context) {
    final future = _breedsFuture;
    if (future == null) return const SizedBox.shrink();
    return FutureBuilder<List<Breed>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: StatusView(
              message: 'Собираем каталог пород…',
              loading: true,
            ),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: SingleChildScrollView(
              child: StatusView(
                message: errorMessage(snapshot.error),
                onRetry: () => _retryBreeds(future),
              ),
            ),
          );
        }
        final breeds = snapshot.requireData;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: breeds.length,
              separatorBuilder: (_, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final breed = breeds[index];
                return Card(
                  elevation: 0,
                  color: Colors.white,
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: CircleAvatar(
                      child: Text(breed.name.substring(0, 1)),
                    ),
                    title: Text(breed.name),
                    subtitle: Text(breed.origin ?? 'Узнать о породе'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => BreedDetailsPage(breed: breed),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

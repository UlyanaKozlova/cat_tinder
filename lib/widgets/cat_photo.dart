import 'package:flutter/material.dart';

import 'status_view.dart';

class CatPhoto extends StatefulWidget {
  const CatPhoto({
    super.key,
    required this.url,
    this.height = 280,
    this.fit = BoxFit.cover,
  });

  final String url;
  final double height;
  final BoxFit fit;

  @override
  State<CatPhoto> createState() => _CatPhotoState();
}

class _CatPhotoState extends State<CatPhoto> {
  // The photo CDN serves public images without CORS headers for byte fetches.
  static const _webImageStrategy = WebHtmlElementStrategy.prefer;
  int _attempt = 0;
  bool _retrying = false;

  Future<void> _retry() async {
    if (_retrying) return;
    _retrying = true;
    final url = widget.url;
    await NetworkImage(url, webHtmlElementStrategy: _webImageStrategy).evict();
    if (!mounted) return;
    setState(() {
      _retrying = false;
      if (widget.url == url) _attempt++;
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: widget.height,
    child: ColoredBox(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Image.network(
        widget.url,
        webHtmlElementStrategy: _webImageStrategy,
        key: ValueKey('${widget.url}:$_attempt'),
        fit: widget.fit,
        semanticLabel: 'Фотография кота',
        loadingBuilder: (context, image, progress) => progress == null
            ? image
            : const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Загрузка фотографии',
                ),
              ),
        errorBuilder: (context, error, stackTrace) => Center(
          child: SingleChildScrollView(
            child: StatusView(
              message: 'Фотография не загрузилась',
              compact: true,
              onRetry: _retry,
            ),
          ),
        ),
      ),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'data/cat_repository.dart';
import 'screens/home_page.dart';

class CatTinderApp extends StatefulWidget {
  const CatTinderApp({super.key, this.repository});

  final CatRepository? repository;

  @override
  State<CatTinderApp> createState() => _CatTinderAppState();
}

class _CatTinderAppState extends State<CatTinderApp> {
  http.Client? _client;
  late final CatRepository _repository;

  @override
  void initState() {
    super.initState();
    final repository = widget.repository;
    if (repository != null) {
      _repository = repository;
    } else {
      final client = http.Client();
      _client = client;
      _repository = HttpCatRepository(
        client: client,
        config: CatApiConfig.fromEnvironment(),
      );
    }
  }

  @override
  void dispose() {
    _client?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const purple = Color(0xFF7955D8);
    final scheme = ColorScheme.fromSeed(seedColor: purple);
    return MaterialApp(
      title: 'Кототиндер',
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFFF7F5FB),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF7F5FB),
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 52),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 52),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: scheme.primaryContainer,
        ),
      ),
      home: HomePage(repository: _repository),
    );
  }
}

const networkTimeout = Duration(seconds: 10);

class CatApiConfig {
  const CatApiConfig({
    required this.apiKey,
    this.baseUrl = 'https://api.thecatapi.com/v1',
  });

  factory CatApiConfig.fromEnvironment() => const CatApiConfig(
    apiKey: String.fromEnvironment('CAT_API_KEY'),
    baseUrl: String.fromEnvironment(
      'CAT_API_BASE_URL',
      defaultValue: 'https://api.thecatapi.com/v1',
    ),
  );

  final String apiKey;
  final String baseUrl;
}

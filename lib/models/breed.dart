class BreedFact {
  const BreedFact(this.label, this.value);

  final String label;
  final String value;
}

class Breed {
  const Breed({
    required this.id,
    required this.name,
    this.description,
    this.temperament,
    this.origin,
    this.lifeSpan,
    this.weight,
    this.facts = const [],
  });

  final String id;
  final String name;
  final String? description;
  final String? temperament;
  final String? origin;
  final String? lifeSpan;
  final String? weight;
  final List<BreedFact> facts;

  List<BreedFact> get summary => [
    BreedFact('Темперамент', temperament ?? 'Не указано'),
    BreedFact('Происхождение', origin ?? 'Не указано'),
    BreedFact('Продолжительность жизни', _withUnit(lifeSpan, 'лет')),
    BreedFact('Вес', _withUnit(weight, 'кг')),
  ];

  factory Breed.fromJson(Map<String, dynamic> json) {
    final weightData = json['weight'];
    if (weightData != null && weightData is! Map<String, dynamic>) {
      throw const FormatException('Invalid breed weight');
    }
    final weight = weightData is Map<String, dynamic>
        ? _optionalText(weightData, 'metric')
        : null;
    final facts = <BreedFact>[];
    if (weight != null) facts.add(BreedFact('Вес', '$weight кг'));
    if (weightData is Map<String, dynamic>) {
      final imperial = _optionalText(weightData, 'imperial');
      if (imperial != null) {
        facts.add(BreedFact('Вес (фунты)', imperial));
      }
    }
    for (final entry in json.entries) {
      final raw = entry.value;
      if (_internalFields.contains(entry.key) || raw == null) continue;
      if (entry.key == 'height' && raw is Map<String, dynamic>) {
        final metric = _optionalText(raw, 'metric');
        final imperial = _optionalText(raw, 'imperial');
        if (metric != null) facts.add(BreedFact('Рост', '$metric см'));
        if (imperial != null) facts.add(BreedFact('Рост (дюймы)', imperial));
        continue;
      }
      final value = _formatValue(entry.key, raw);
      if (value.isNotEmpty) {
        facts.add(BreedFact(_labels[entry.key] ?? entry.key, value));
      }
    }
    return Breed(
      id: requiredText(json, 'id'),
      name: requiredText(json, 'name'),
      description: _optionalText(json, 'description'),
      temperament: _optionalText(json, 'temperament'),
      origin: _optionalText(json, 'origin'),
      lifeSpan: _optionalText(json, 'life_span'),
      weight: weight,
      facts: List.unmodifiable(facts),
    );
  }

  static String _withUnit(String? value, String unit) =>
      value == null ? 'Не указано' : '$value $unit';

  static const _internalFields = {
    'id',
    'name',
    'description',
    'weight',
    'image',
    'reference_image_id',
    'species_id',
  };

  static const _flags = {
    'indoor',
    'lap',
    'experimental',
    'hairless',
    'natural',
    'rare',
    'rex',
    'suppressed_tail',
    'short_legs',
    'hypoallergenic',
  };

  static const _ratings = {
    'adaptability',
    'affection_level',
    'child_friendly',
    'dog_friendly',
    'energy_level',
    'grooming',
    'health_issues',
    'intelligence',
    'shedding_level',
    'social_needs',
    'stranger_friendly',
    'vocalisation',
    'cat_friendly',
  };

  static const _labels = {
    'temperament': 'Темперамент',
    'origin': 'Происхождение',
    'country_code': 'Код страны',
    'country_codes': 'Коды стран',
    'life_span': 'Продолжительность жизни',
    'height': 'Рост',
    'alt_names': 'Другие названия',
    'breed_group': 'Группа пород',
    'history': 'История породы',
    'bred_for': 'Назначение',
    'perfect_for': 'Подходит для',
    'adaptability': 'Адаптивность',
    'affection_level': 'Ласковость',
    'child_friendly': 'Отношение к детям',
    'dog_friendly': 'Отношение к собакам',
    'cat_friendly': 'Отношение к другим котам',
    'energy_level': 'Активность',
    'grooming': 'Потребность в уходе',
    'health_issues': 'Предрасположенность к болезням',
    'intelligence': 'Интеллект',
    'shedding_level': 'Линька',
    'social_needs': 'Потребность в общении',
    'stranger_friendly': 'Отношение к незнакомцам',
    'vocalisation': 'Разговорчивость',
    'indoor': 'Домашнее содержание',
    'lap': 'Любит сидеть на коленях',
    'experimental': 'Экспериментальная порода',
    'hairless': 'Бесшёрстная',
    'natural': 'Естественное происхождение',
    'rare': 'Редкая порода',
    'rex': 'Кудрявая шерсть',
    'suppressed_tail': 'Укороченный хвост',
    'short_legs': 'Короткие лапы',
    'hypoallergenic': 'Гипоаллергенность',
    'cfa_url': 'CFA',
    'vetstreet_url': 'Vetstreet',
    'vcahospitals_url': 'VCA Hospitals',
    'wikipedia_url': 'Wikipedia',
  };

  static String _formatValue(String key, Object value) {
    if (value is String) {
      final text = value.trim();
      return key == 'life_span' && text.isNotEmpty ? '$text лет' : text;
    }
    if (_flags.contains(key) && value is num) {
      return value == 0 ? 'Нет' : 'Да';
    }
    if (_ratings.contains(key) && value is num) return '$value / 5';
    if (value is List) return value.map((item) => '$item').join(', ');
    if (value is Map) {
      return value.entries
          .map((item) => '${item.key}: ${item.value}')
          .join(', ');
    }
    return '$value';
  }
}

String requiredText(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Invalid $key');
  }
  return value.trim();
}

String? _optionalText(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! String) throw FormatException('Invalid $key');
  return value.trim().isEmpty ? null : value.trim();
}

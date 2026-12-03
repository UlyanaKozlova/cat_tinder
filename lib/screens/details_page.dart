import 'package:flutter/material.dart';

import '../models/breed.dart';
import '../models/cat.dart';
import '../widgets/cat_photo.dart';

class CatDetailsPage extends StatelessWidget {
  const CatDetailsPage({super.key, required this.cat});

  final Cat cat;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Знакомимся ближе')),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: CatPhoto(url: cat.imageUrl, fit: BoxFit.contain),
              ),
              const SizedBox(height: 24),
              BreedInformation(breed: cat.breed, full: true),
            ],
          ),
        ),
      ),
    ),
  );
}

class BreedDetailsPage extends StatelessWidget {
  const BreedDetailsPage({super.key, required this.breed});

  final Breed breed;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('О породе')),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [BreedInformation(breed: breed)],
          ),
        ),
      ),
    ),
  );
}

class BreedInformation extends StatelessWidget {
  const BreedInformation({super.key, required this.breed, this.full = false});

  final Breed breed;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final facts = full ? breed.facts : breed.summary;
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(breed.name, style: theme.textTheme.headlineMedium),
          const SizedBox(height: 16),
          Text(
            breed.description ?? 'Описание этой породы пока не указано.',
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
          ),
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 28),
            Text('Характер и особенности', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
          ],
          for (final fact in facts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fact.label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(fact.value, style: theme.textTheme.bodyLarge),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

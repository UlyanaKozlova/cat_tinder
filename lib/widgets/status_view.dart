import 'package:flutter/material.dart';

class StatusView extends StatelessWidget {
  const StatusView({
    super.key,
    required this.message,
    this.onRetry,
    this.loading = false,
    this.compact = false,
  });

  final String message;
  final VoidCallback? onRetry;
  final bool loading;
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(compact ? 16 : 28),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (loading)
          const CircularProgressIndicator()
        else
          Icon(
            Icons.cloud_off_rounded,
            size: compact ? 28 : 42,
            color: Theme.of(context).colorScheme.primary,
          ),
        const SizedBox(height: 16),
        Text(message, textAlign: TextAlign.center),
        if (onRetry != null) ...[
          const SizedBox(height: 16),
          Semantics(
            identifier: 'retry_button',
            key: const Key('retry_button'),
            child: FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Повторить'),
            ),
          ),
        ],
      ],
    ),
  );
}

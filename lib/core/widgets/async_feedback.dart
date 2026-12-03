import 'package:flutter/material.dart';
import '../design/ochat_design.dart';

class AsyncFeedback extends StatelessWidget {
  const AsyncFeedback({
    super.key,
    required this.message,
    this.onRetry,
    this.icon = Icons.error_outline,
  });
  final String message;
  final VoidCallback? onRetry;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.all(OchatSpace.x4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: context.colors.tertiaryText, size: 24),
          const SizedBox(height: OchatSpace.x2),
          Text(message, textAlign: TextAlign.center, style: OchatText.body),
          if (onRetry != null) ...[
            const SizedBox(height: OchatSpace.x2),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('새로고침'),
            ),
          ],
        ],
      ),
    ),
  );
}

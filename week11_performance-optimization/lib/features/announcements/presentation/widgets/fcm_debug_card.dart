import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../infrastructure/messaging/push_provider.dart';

/// Kartu debug token FCM.
///
/// Optimasi: memakai `select` supaya widget ini hanya rebuild ketika teks
/// token benar-benar berubah, bukan setiap kali provider lain berubah.
class FcmDebugCard extends ConsumerWidget {
  const FcmDebugCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final token = ref.watch(fcmTokenProvider.select(_truncate));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Registration token (terpotong)'),
            const SizedBox(height: 4),
            Text(token, style: const TextStyle(fontFamily: 'monospace')),
          ],
        ),
      ),
    );
  }
}

String _truncate(String? token) {
  if (token == null) return 'Belum tersedia';
  return token.length <= 12 ? token : '${token.substring(0, 12)}...';
}

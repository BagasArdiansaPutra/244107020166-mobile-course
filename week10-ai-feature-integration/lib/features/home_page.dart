import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../ai/ai_providers.dart';
import '../routes.dart';

/// Halaman depan: pintu masuk ke empat fitur dan status konfigurasi AI.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(aiReadyProvider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Playground'),
        actions: [
          IconButton(
            tooltip: 'Pengaturan',
            onPressed: () => context.push(AppRoute.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Fitur AI',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Semua fitur memakai Google Gemini. Kunci API disimpan di secure '
            'storage perangkat, bukan di dalam kode.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          if (!ready) const _ApiKeyBanner(),
          _FeatureTile(
            icon: Icons.chat_bubble_outline,
            title: 'Chat',
            subtitle: 'Tanya jawab dengan riwayat percakapan',
            onTap: () => context.push(AppRoute.chat),
          ),
          const SizedBox(height: 12),
          _FeatureTile(
            icon: Icons.document_scanner_outlined,
            title: 'OCR Gambar',
            subtitle: 'Ambil teks dari foto catatan atau slide',
            onTap: () => context.push(AppRoute.ocr),
          ),
          const SizedBox(height: 12),
          _FeatureTile(
            icon: Icons.mic_none_outlined,
            title: 'Speech to Text',
            subtitle: 'Rekam ucapan, lalu ringkas otomatis',
            onTap: () => context.push(AppRoute.speech),
          ),
          const SizedBox(height: 12),
          _FeatureTile(
            icon: Icons.key_outlined,
            title: 'Pengaturan',
            subtitle: ready
                ? 'API key tersimpan, siap dipakai'
                : 'Isi API key Gemini untuk mulai',
            onTap: () => context.push(AppRoute.settings),
          ),
        ],
      ),
    );
  }
}

class _ApiKeyBanner extends StatelessWidget {
  const _ApiKeyBanner();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: scheme.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'API key Gemini belum diatur. Fitur chat, OCR, dan speech akan '
              'mengarahkan Anda ke Pengaturan.',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(subtitle, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

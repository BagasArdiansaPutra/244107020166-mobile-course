import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/ai_providers.dart';
import '../../core/failures.dart';

/// Layar Pengaturan: menyimpan API key Gemini di secure storage.
///
/// Kunci tidak pernah ditampilkan penuh setelah tersimpan; hanya 4 karakter
/// awal dan 4 karakter akhir yang dipakai sebagai penanda.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final _controller = TextEditingController();
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _controller.text = ref.read(apiKeyProvider).value ?? '';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apiKey = ref.watch(apiKeyProvider);
    final model = ref.watch(aiModelLabelProvider);

    ref.listen(apiKeyProvider, (previous, next) {
      final value = next.value ?? '';
      if (value.isNotEmpty && _controller.text != value) {
        _controller.text = value;
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Gemini API key', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Buat kunci di Google AI Studio, lalu tempel di sini. Kunci '
            'disimpan dengan flutter_secure_storage dan tidak ditulis ke kode.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'API key',
              hintText: 'AIza...',
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Tampilkan' : 'Sembunyikan',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure ? Icons.visibility_outlined : Icons.visibility_off,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: apiKey.isLoading
                      ? null
                      : () async {
                          await ref
                              .read(apiKeyProvider.notifier)
                              .save(_controller.text);
                          if (!context.mounted) return;
                          final state = ref.read(apiKeyProvider);
                          final message = state.hasError
                              ? messageFor(state.error!)
                              : 'API key tersimpan.';
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(message)));
                        },
                  child: const Text('Simpan'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: apiKey.isLoading
                      ? null
                      : () async {
                          await ref.read(apiKeyProvider.notifier).clear();
                          _controller.clear();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('API key dihapus dari perangkat.'),
                            ),
                          );
                        },
                  child: const Text('Hapus'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _StatusCard(apiKey: apiKey),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: const Icon(Icons.memory_outlined),
              title: const Text('Model'),
              subtitle: Text('$model (multimodal: teks + gambar)'),
            ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: ListTile(
              leading: Icon(Icons.privacy_tip_outlined),
              title: Text('Privasi'),
              subtitle: Text(
                'Hanya teks dan gambar yang Anda kirim yang diteruskan ke '
                'Gemini. Audio speech diproses di perangkat.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.apiKey});

  final AsyncValue<String?> apiKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final key = apiKey.value;
    final Widget content;
    if (apiKey.isLoading) {
      content = const Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 12),
          Text('Memuat...'),
        ],
      );
    } else if (apiKey.hasError) {
      content = Text(
        messageFor(apiKey.error!),
        style: TextStyle(color: theme.colorScheme.error),
      );
    } else if (key == null || key.isEmpty) {
      content = const Text('Belum ada API key tersimpan.');
    } else {
      content = Text('Tersimpan: ${_mask(key)}');
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              key == null || key.isEmpty
                  ? Icons.key_off_outlined
                  : Icons.verified_outlined,
              color: key == null || key.isEmpty
                  ? theme.colorScheme.outline
                  : theme.colorScheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(child: content),
          ],
        ),
      ),
    );
  }

  static String _mask(String key) {
    if (key.length <= 8) return '********';
    return '${key.substring(0, 4)}...${key.substring(key.length - 4)}';
  }
}

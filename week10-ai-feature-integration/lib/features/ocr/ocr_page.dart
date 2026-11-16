import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../ai/ai_providers.dart';
import '../../core/failures.dart';

/// Layar OCR: pilih gambar, kirim ke Gemini vision, tampilkan teksnya.
///
/// Gambar dibatasi `maxWidth` 1600 px sebelum dikirim supaya payload tetap
/// kecil dan biaya token tidak membengkak.
class OcrPage extends ConsumerStatefulWidget {
  const OcrPage({super.key});

  @override
  ConsumerState<OcrPage> createState() => _OcrPageState();
}

class _OcrPageState extends ConsumerState<OcrPage> {
  final _picker = ImagePicker();

  Uint8List? _bytes;
  String _mimeType = 'image/jpeg';
  String? _result;
  String? _error;
  bool _loading = false;

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _mimeType = file.mimeType ?? _mimeFromName(file.name);
        _result = null;
        _error = null;
      });
      await _extract(bytes);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = _describePickerError(error));
    }
  }

  Future<void> _extract(Uint8List bytes) async {
    final service = ref.read(geminiServiceProvider);
    if (service == null) {
      setState(() => _error = const MissingApiKeyFailure().message);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final text = await service.extractText(bytes: bytes, mimeType: _mimeType);
      if (!mounted) return;
      setState(() {
        _result = text;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = messageFor(error);
      });
    }
  }

  Future<void> _copy() async {
    final text = _result;
    if (text == null) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Teks disalin ke clipboard')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('OCR Gambar')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _loading ? null : () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Kamera'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _loading ? null : () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Galeri'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_bytes != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                _bytes!,
                height: 220,
                width: double.infinity,
                fit: BoxFit.cover,
                cacheWidth: 880,
              ),
            ),
          if (_bytes == null)
            Container(
              height: 180,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Belum ada gambar dipilih',
                style: theme.textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 16),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: CircularProgressIndicator(),
              ),
            ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          if (_result != null) ...[
            Row(
              children: [
                Expanded(
                  child: Text('Hasil OCR', style: theme.textTheme.titleMedium),
                ),
                TextButton.icon(
                  onPressed: _copy,
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Salin'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(_result!),
            ),
          ],
        ],
      ),
    );
  }

  String _mimeFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.heic')) return 'image/heic';
    return 'image/jpeg';
  }

  String _describePickerError(Object error) {
    if (error is PlatformException) {
      final code = error.code.toLowerCase();
      if (code.contains('denied') || code.contains('permission')) {
        return const PermissionFailure(
          'Izin kamera/galeri ditolak. Aktifkan lewat Pengaturan perangkat.',
        ).message;
      }
    }
    return messageFor(error);
  }
}

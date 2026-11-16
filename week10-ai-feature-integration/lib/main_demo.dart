import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ai/ai_providers.dart';
import 'ai/api_key_store.dart';
import 'ai/gemini_service.dart';
import 'app.dart';

/// Entry point khusus pengambilan screenshot dokumentasi.
///
/// Bukan aplikasi produksi, hanya harness (pola yang sama dengan
/// `lib/main_perf.dart` di Week 11):
/// - API key palsu disuntikkan lewat override supaya halaman chat/OCR/speech
///   bisa dibuka tanpa kunci asli;
/// - [GeminiService] diganti versi offline supaya screenshot percakapan bisa
///   diambil tanpa memanggil jaringan dan tanpa membakar kuota.
///
/// Jalankan:
///   flutter run -d chrome -t lib/main_demo.dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ProviderScope(
      overrides: [
        apiKeyStoreProvider.overrideWithValue(
          InMemoryApiKeyStore('demo-key-for-screenshots-only-0000'),
        ),
        geminiServiceProvider.overrideWithValue(const _DemoGeminiService()),
      ],
      child: const AiPlaygroundApp(themeMode: ThemeMode.light),
    ),
  );
}

/// Balasan contoh untuk screenshot. Tidak melakukan I/O apa pun.
class _DemoGeminiService implements GeminiService {
  const _DemoGeminiService();

  @override
  Future<String> chat(
    String message, {
    List<ChatTurn> history = const [],
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return 'StatelessWidget tidak menyimpan state dan hanya dibangun sekali '
        'perubahan input. StatefulWidget menyimpan state yang bisa berubah '
        'lewat setState, misalnya nilai counter atau isi TextField.';
  }

  @override
  Future<String> extractText({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    return 'Struktur Data - Pertemuan 9\n'
        '1. Stack: LIFO\n'
        '2. Queue: FIFO\n'
        '3. Kompleksitas push/pop: O(1)';
  }

  @override
  Future<String> summarize(String transcript) async {
    return '- Stack memakai urutan LIFO, queue memakai FIFO.\n'
        '- push dan pop pada stack berjalan O(1).\n'
        '- Queue dipakai untuk penjadwalan proses.';
  }
}

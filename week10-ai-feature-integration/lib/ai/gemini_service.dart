import 'dart:typed_data';

import 'package:google_generative_ai/google_generative_ai.dart';

import '../core/failures.dart';
import 'ai_config.dart';

/// Satu giliran percakapan yang dikirim ulang ke model.
///
/// `isUser` menentukan role `user` atau `model` pada payload Gemini. Riwayat
/// disimpan di notifier, bukan di service, supaya service tetap stateless dan
/// mudah diuji.
class ChatTurn {
  const ChatTurn({required this.isUser, required this.text});

  final bool isUser;
  final String text;
}

/// Kontrak layanan AI yang dipakai lapisan presentasi.
abstract interface class GeminiService {
  /// Menjawab [message] dengan konteks [history].
  Future<String> chat(String message, {List<ChatTurn> history = const []});

  /// Membaca teks pada gambar (OCR) memakai model multimodal.
  Future<String> extractText({
    required Uint8List bytes,
    required String mimeType,
  });

  /// Merangkum [transcript] hasil speech-to-text.
  Future<String> summarize(String transcript);
}

/// Implementasi [GeminiService] di atas `google_generative_ai`.
final class GeminiAiService implements GeminiService {
  GeminiAiService({required String apiKey, String modelName = AiConfig.model})
    : _model = GenerativeModel(
        model: modelName,
        apiKey: apiKey,
        systemInstruction: Content.system(AiConfig.chatSystemInstruction),
        generationConfig: GenerationConfig(
          temperature: 0.7,
          maxOutputTokens: 1024,
        ),
      );

  final GenerativeModel _model;

  @override
  Future<String> chat(String message, {List<ChatTurn> history = const []}) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const InputFailure('Pesan tidak boleh kosong.');
    }
    if (trimmed.length > AiConfig.maxChatChars) {
      throw const InputFailure(
        'Pesan terlalu panjang. Maksimal ${AiConfig.maxChatChars} karakter.',
      );
    }

    final contents = <Content>[
      for (final turn in history)
        Content(turn.isUser ? 'user' : 'model', [TextPart(turn.text)]),
      Content.text(trimmed),
    ];
    return _run(() => _model.generateContent(contents));
  }

  @override
  Future<String> extractText({
    required Uint8List bytes,
    required String mimeType,
  }) {
    if (bytes.isEmpty) {
      throw const InputFailure('Gambar kosong. Pilih gambar lain.');
    }
    if (bytes.length > AiConfig.maxImageBytes) {
      throw const InputFailure('Gambar terlalu besar (maksimal 4 MB).');
    }
    final content = Content.multi([
      TextPart(AiConfig.ocrPrompt),
      DataPart(mimeType, bytes),
    ]);
    return _run(() => _model.generateContent([content]));
  }

  @override
  Future<String> summarize(String transcript) {
    final trimmed = transcript.trim();
    if (trimmed.isEmpty) {
      throw const InputFailure('Transkrip masih kosong.');
    }
    return _run(
      () => _model.generateContent([
        Content.text('${AiConfig.speechSummaryPrompt}\n\n$trimmed'),
      ]),
    );
  }

  Future<String> _run(
    Future<GenerateContentResponse> Function() request,
  ) async {
    try {
      final response = await request();
      final text = response.text?.trim();
      if (text == null || text.isEmpty) {
        throw const AiFailure(
          'Model tidak mengembalikan jawaban. Coba lagi atau ubah prompt.',
        );
      }
      return text;
    } on Failure {
      rethrow;
    } on Object catch (error) {
      throw AiFailure(_describe(error));
    }
  }

  String _describe(Object error) {
    final raw = error.toString().replaceFirst('Exception: ', '');
    if (raw.contains('API key not valid') ||
        raw.contains('API_KEY_INVALID') ||
        raw.contains('permission')) {
      return 'API key ditolak oleh Gemini. Periksa kembali di Pengaturan.';
    }
    if (raw.contains('quota') || raw.contains('RESOURCE_EXHAUSTED')) {
      return 'Kuota Gemini habis. Coba lagi nanti.';
    }
    if (raw.contains('SocketException') ||
        raw.contains('Failed host lookup') ||
        raw.contains('network')) {
      return 'Tidak dapat terhubung ke Gemini. Periksa koneksi internet.';
    }
    return raw.isEmpty ? 'Permintaan ke Gemini gagal.' : raw;
  }
}

import 'dart:typed_data';

import 'package:week10_ai_feature_integration/ai/gemini_service.dart';

/// Implementasi [GeminiService] palsu untuk unit test.
///
/// Tidak pernah menyentuh jaringan, sehingga test cepat dan deterministik.
/// [error] dipakai untuk mensimulasikan kegagalan Gemini.
class FakeGeminiService implements GeminiService {
  FakeGeminiService({this.reply = 'jawaban palsu', this.error});

  final String reply;
  final Object? error;

  int chatCalls = 0;
  String? lastMessage;
  List<ChatTurn> lastHistory = const [];
  Uint8List? lastImage;
  String? lastMimeType;
  String? lastTranscript;

  @override
  Future<String> chat(
    String message, {
    List<ChatTurn> history = const [],
  }) async {
    chatCalls++;
    lastMessage = message;
    lastHistory = history;
    if (error != null) throw error!;
    return reply;
  }

  @override
  Future<String> extractText({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    lastImage = bytes;
    lastMimeType = mimeType;
    if (error != null) throw error!;
    return reply;
  }

  @override
  Future<String> summarize(String transcript) async {
    lastTranscript = transcript;
    if (error != null) throw error!;
    return reply;
  }
}

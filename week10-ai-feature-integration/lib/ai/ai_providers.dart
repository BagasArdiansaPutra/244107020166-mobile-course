import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/failures.dart';
import 'ai_config.dart';
import 'api_key_store.dart';
import 'gemini_service.dart';

/// Titik wiring tunggal untuk fitur AI.
///
/// Widget hanya membaca provider di bawah; tidak ada yang membuat
/// `GenerativeModel` atau menyentuh secure storage secara langsung.

/// Penyimpanan API key. Diganti fake saat unit test.
final apiKeyStoreProvider = Provider<ApiKeyStore>((ref) {
  return SecureApiKeyStore();
});

/// API key aktif, dimuat sekali dari secure storage.
final apiKeyProvider = AsyncNotifierProvider<ApiKeyNotifier, String?>(
  ApiKeyNotifier.new,
);

class ApiKeyNotifier extends AsyncNotifier<String?> {
  @override
  Future<String?> build() => ref.watch(apiKeyStoreProvider).read();

  /// Menyimpan kunci baru lalu menandai provider AI agar dibuat ulang.
  Future<void> save(String value) async {
    final trimmed = value.trim();
    if (!looksLikeApiKey(trimmed)) {
      state = AsyncError(
        const StorageFailure(
          'API key terlalu pendek atau mengandung spasi. '
          'Salin ulang dari Google AI Studio.',
        ),
        StackTrace.current,
      );
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await ref.read(apiKeyStoreProvider).write(trimmed);
      return trimmed;
    });
  }

  Future<void> clear() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await ref.read(apiKeyStoreProvider).clear();
      return null;
    });
  }
}

/// Service Gemini, atau `null` bila API key belum diisi.
///
/// Nullable (bukan melempar) supaya halaman bisa menampilkan panduan
/// "isi API key dulu" alih-alih layar error yang tidak informatif.
final geminiServiceProvider = Provider<GeminiService?>((ref) {
  final key = ref.watch(apiKeyProvider).value;
  if (key == null || key.isEmpty) return null;
  return GeminiAiService(apiKey: key);
});

/// Satu pesan pada layar chat.
class ChatMessage {
  const ChatMessage({required this.text, required this.isUser});

  final String text;
  final bool isUser;
}

/// State layar chat: daftar pesan, status kirim, dan error terakhir.
class ChatState {
  const ChatState({this.messages = const [], this.sending = false, this.error});

  final List<ChatMessage> messages;
  final bool sending;
  final String? error;

  bool get isEmpty => messages.isEmpty;

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? sending,
    String? error,
    bool clearError = false,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      sending: sending ?? this.sending,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final chatProvider = NotifierProvider<ChatNotifier, ChatState>(
  ChatNotifier.new,
);

class ChatNotifier extends Notifier<ChatState> {
  @override
  ChatState build() => const ChatState();

  /// Mengirim [text] beserta riwayat sebelumnya, lalu menyimpan balasan.
  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.sending) return;

    final service = ref.read(geminiServiceProvider);
    if (service == null) {
      state = state.copyWith(error: const MissingApiKeyFailure().message);
      return;
    }

    final history = [
      for (final message in state.messages)
        ChatTurn(isUser: message.isUser, text: message.text),
    ];
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(text: trimmed, isUser: true),
      ],
      sending: true,
      clearError: true,
    );

    try {
      final reply = await service.chat(trimmed, history: history);
      state = state.copyWith(
        messages: [
          ...state.messages,
          ChatMessage(text: reply, isUser: false),
        ],
        sending: false,
      );
    } on Object catch (error) {
      state = state.copyWith(sending: false, error: messageFor(error));
    }
  }

  void clear() => state = const ChatState();
}

/// Nilai turunan untuk indikator di halaman Home.
final aiReadyProvider = Provider<bool>((ref) {
  return ref.watch(apiKeyProvider).value?.isNotEmpty ?? false;
});

/// Nama model yang ditampilkan di Pengaturan.
final aiModelLabelProvider = Provider<String>((ref) => AiConfig.model);

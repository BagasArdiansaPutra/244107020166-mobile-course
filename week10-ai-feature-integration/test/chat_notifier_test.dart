import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week10_ai_feature_integration/ai/ai_providers.dart';
import 'package:week10_ai_feature_integration/ai/api_key_store.dart';
import 'package:week10_ai_feature_integration/core/failures.dart';

import 'support/fake_gemini.dart';

void main() {
  ProviderContainer containerWith({
    required FakeGeminiService? service,
    String? apiKey = 'AIzaSyD-1234567890abcdefghijklmnop',
  }) {
    return ProviderContainer.test(
      overrides: [
        apiKeyStoreProvider.overrideWithValue(InMemoryApiKeyStore(apiKey)),
        geminiServiceProvider.overrideWithValue(service),
      ],
    );
  }

  group('ChatNotifier', () {
    test('mengirim pesan lalu menyimpan balasan model', () async {
      final service = FakeGeminiService(reply: 'StatelessWidget immutable.');
      final container = containerWith(service: service);
      await container.read(apiKeyProvider.future);

      await container.read(chatProvider.notifier).send('  Apa itu Stateless? ');

      final state = container.read(chatProvider);
      expect(state.sending, isFalse);
      expect(state.error, isNull);
      expect(state.messages, hasLength(2));
      expect(state.messages.first.isUser, isTrue);
      expect(state.messages.first.text, 'Apa itu Stateless?');
      expect(state.messages.last.isUser, isFalse);
      expect(state.messages.last.text, 'StatelessWidget immutable.');
      expect(service.chatCalls, 1);
      expect(service.lastHistory, isEmpty);
    });

    test('mengirim riwayat sebelumnya sebagai konteks', () async {
      final service = FakeGeminiService();
      final container = containerWith(service: service);
      await container.read(apiKeyProvider.future);

      final notifier = container.read(chatProvider.notifier);
      await notifier.send('pertama');
      await notifier.send('kedua');

      expect(service.lastHistory, hasLength(2));
      expect(service.lastHistory.first.text, 'pertama');
      expect(service.lastHistory.last.isUser, isFalse);
    });

    test('mencatat pesan error tanpa menghapus pesan pengguna', () async {
      final service = FakeGeminiService(error: const AiFailure('kuota habis'));
      final container = containerWith(service: service);
      await container.read(apiKeyProvider.future);

      await container.read(chatProvider.notifier).send('halo');

      final state = container.read(chatProvider);
      expect(state.sending, isFalse);
      expect(state.error, 'kuota habis');
      expect(state.messages, hasLength(1));
    });

    test('memberi pesan jelas saat API key belum diisi', () async {
      final container = containerWith(service: null, apiKey: null);
      await container.read(apiKeyProvider.future);

      await container.read(chatProvider.notifier).send('halo');

      final state = container.read(chatProvider);
      expect(state.messages, isEmpty);
      expect(state.error, const MissingApiKeyFailure().message);
    });

    test('clear mengosongkan riwayat', () async {
      final container = containerWith(service: FakeGeminiService());
      await container.read(apiKeyProvider.future);

      await container.read(chatProvider.notifier).send('halo');
      container.read(chatProvider.notifier).clear();

      expect(container.read(chatProvider).messages, isEmpty);
    });
  });
}

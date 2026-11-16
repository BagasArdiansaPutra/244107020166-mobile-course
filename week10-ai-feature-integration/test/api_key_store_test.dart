import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week10_ai_feature_integration/ai/ai_providers.dart';
import 'package:week10_ai_feature_integration/ai/api_key_store.dart';

void main() {
  group('InMemoryApiKeyStore', () {
    test('menyimpan, membaca, dan menghapus nilai', () async {
      final store = InMemoryApiKeyStore();
      expect(await store.read(), isNull);

      await store.write('  AIzaSyD-1234567890abcdefghijklmnop  ');
      expect(await store.read(), 'AIzaSyD-1234567890abcdefghijklmnop');

      await store.clear();
      expect(await store.read(), isNull);
    });
  });

  group('ApiKeyNotifier', () {
    test('build membaca nilai awal dari store', () async {
      final store = InMemoryApiKeyStore('AIzaSyD-1234567890abcdefghijklmnop');
      final container = ProviderContainer.test(
        overrides: [apiKeyStoreProvider.overrideWithValue(store)],
      );

      expect(
        await container.read(apiKeyProvider.future),
        'AIzaSyD-1234567890abcdefghijklmnop',
      );
    });

    test('save menolak kunci yang terlalu pendek', () async {
      final store = InMemoryApiKeyStore();
      final container = ProviderContainer.test(
        overrides: [apiKeyStoreProvider.overrideWithValue(store)],
      );
      await container.read(apiKeyProvider.future);

      await container.read(apiKeyProvider.notifier).save('pendek');

      expect(container.read(apiKeyProvider).hasError, isTrue);
      expect(await store.read(), isNull);
    });

    test('save menyimpan kunci valid lalu clear menghapusnya', () async {
      final store = InMemoryApiKeyStore();
      final container = ProviderContainer.test(
        overrides: [apiKeyStoreProvider.overrideWithValue(store)],
      );
      await container.read(apiKeyProvider.future);

      await container
          .read(apiKeyProvider.notifier)
          .save('AIzaSyD-1234567890abcdefghijklmnop');
      expect(
        container.read(apiKeyProvider).value,
        'AIzaSyD-1234567890abcdefghijklmnop',
      );
      expect(await store.read(), 'AIzaSyD-1234567890abcdefghijklmnop');

      await container.read(apiKeyProvider.notifier).clear();
      expect(container.read(apiKeyProvider).value, isNull);
      expect(await store.read(), isNull);
    });
  });
}

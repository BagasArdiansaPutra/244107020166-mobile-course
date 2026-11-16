import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week10_ai_feature_integration/ai/ai_providers.dart';
import 'package:week10_ai_feature_integration/ai/api_key_store.dart';
import 'package:week10_ai_feature_integration/app.dart';

void main() {
  Widget appWith({String? apiKey}) {
    return ProviderScope(
      overrides: [
        apiKeyStoreProvider.overrideWithValue(InMemoryApiKeyStore(apiKey)),
      ],
      child: const AiPlaygroundApp(),
    );
  }

  testWidgets('Home menampilkan empat fitur dan banner tanpa API key', (
    tester,
  ) async {
    await tester.pumpWidget(appWith());
    await tester.pumpAndSettle();

    expect(find.text('AI Playground'), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('OCR Gambar'), findsOneWidget);
    expect(find.text('Speech to Text'), findsOneWidget);
    expect(find.textContaining('API key Gemini belum diatur'), findsOneWidget);
  });

  testWidgets('Home tidak menampilkan banner saat API key tersimpan', (
    tester,
  ) async {
    await tester.pumpWidget(
      appWith(apiKey: 'AIzaSyD-1234567890abcdefghijklmnop'),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('API key Gemini belum diatur'), findsNothing);
  });

  testWidgets('Fitur AI tanpa API key dialihkan ke Pengaturan', (tester) async {
    await tester.pumpWidget(appWith());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();

    expect(find.text('Gemini API key'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Pengaturan'), findsOneWidget);
  });

  testWidgets('Pengaturan dapat menyimpan API key', (tester) async {
    final store = InMemoryApiKeyStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiKeyStoreProvider.overrideWithValue(store)],
        child: const AiPlaygroundApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Pengaturan'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField),
      'AIzaSyD-1234567890abcdefghijklmnop',
    );
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(await store.read(), 'AIzaSyD-1234567890abcdefghijklmnop');
    expect(find.textContaining('Tersimpan: AIza'), findsOneWidget);
  });
}

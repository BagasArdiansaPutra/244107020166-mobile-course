import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'ai/ai_providers.dart';
import 'features/chat/chat_page.dart';
import 'features/home_page.dart';
import 'features/ocr/ocr_page.dart';
import 'features/settings/settings_page.dart';
import 'features/speech/speech_page.dart';
import 'routes.dart';

/// Router terpusat: setiap fitur punya rute sendiri.
///
/// Guard memakai [aiGuardRedirect]: fitur yang memanggil Gemini diarahkan ke
/// Pengaturan selama API key belum tersedia. `refreshListenable` dibuat dari
/// `ValueNotifier` karena status API key adalah `AsyncValue` (bukan
/// `Listenable`), sehingga GoRouter perlu dipicu manual saat nilainya berubah.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(apiKeyProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: AppRoute.home,
    refreshListenable: refresh,
    redirect: (context, state) {
      final apiKey = ref.read(apiKeyProvider);
      if (apiKey.isLoading) return null;
      return aiGuardRedirect(
        aiReady: apiKey.value?.isNotEmpty ?? false,
        location: state.matchedLocation,
      );
    },
    routes: [
      GoRoute(path: AppRoute.home, builder: (_, _) => const HomePage()),
      GoRoute(path: AppRoute.chat, builder: (_, _) => const ChatPage()),
      GoRoute(path: AppRoute.ocr, builder: (_, _) => const OcrPage()),
      GoRoute(path: AppRoute.speech, builder: (_, _) => const SpeechPage()),
      GoRoute(path: AppRoute.settings, builder: (_, _) => const SettingsPage()),
    ],
  );
});

import 'package:flutter_test/flutter_test.dart';
import 'package:week10_ai_feature_integration/routes.dart';

void main() {
  group('aiGuardRedirect', () {
    test('mengizinkan semua rute saat API key tersedia', () {
      for (final route in [
        AppRoute.home,
        AppRoute.chat,
        AppRoute.ocr,
        AppRoute.speech,
        AppRoute.settings,
      ]) {
        expect(aiGuardRedirect(aiReady: true, location: route), isNull);
      }
    });

    test('mengalihkan fitur AI ke Pengaturan tanpa API key', () {
      expect(
        aiGuardRedirect(aiReady: false, location: AppRoute.chat),
        AppRoute.settings,
      );
      expect(
        aiGuardRedirect(aiReady: false, location: AppRoute.ocr),
        AppRoute.settings,
      );
      expect(
        aiGuardRedirect(aiReady: false, location: AppRoute.speech),
        AppRoute.settings,
      );
    });

    test('Home dan Pengaturan tetap bisa dibuka tanpa API key', () {
      expect(aiGuardRedirect(aiReady: false, location: AppRoute.home), isNull);
      expect(
        aiGuardRedirect(aiReady: false, location: AppRoute.settings),
        isNull,
      );
    });
  });
}

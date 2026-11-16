import 'package:flutter_test/flutter_test.dart';
import 'package:week10_ai_feature_integration/ai/ai_config.dart';

void main() {
  group('looksLikeApiKey', () {
    test('menerima kunci yang panjangnya wajar tanpa spasi', () {
      expect(looksLikeApiKey('AIzaSyD-1234567890abcdefghijklmnop'), isTrue);
    });

    test('menolak kunci pendek', () {
      expect(looksLikeApiKey('AIza123'), isFalse);
    });

    test('menolak kunci yang mengandung spasi', () {
      expect(looksLikeApiKey('AIzaSyD 1234567890abcdefghijklmnop'), isFalse);
    });

    test('mengabaikan spasi di awal dan akhir', () {
      expect(
        looksLikeApiKey('   AIzaSyD-1234567890abcdefghijklmnop   '),
        isTrue,
      );
    });
  });
}

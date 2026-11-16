/// Path rute dan aturan pengalihan aplikasi.
///
/// Dipisah dari `router.dart` supaya logika guard berupa fungsi murni dan
/// bisa diuji tanpa membangun `GoRouter` atau widget.
abstract final class AppRoute {
  static const home = '/';
  static const chat = '/chat';
  static const ocr = '/ocr';
  static const speech = '/speech';
  static const settings = '/settings';

  /// Rute yang benar-benar memanggil Gemini dan karenanya butuh API key.
  static const needsApiKey = {chat, ocr, speech};
}

/// Menentukan apakah [location] harus dialihkan ke Pengaturan.
///
/// Mengembalikan `null` bila navigasi boleh lanjut. Saat API key masih dimuat
/// ([aiReady] belum pasti) guard sengaja tidak mengalihkan agar aplikasi tidak
/// berkedip ke Pengaturan pada frame pertama.
String? aiGuardRedirect({required bool aiReady, required String location}) {
  if (aiReady) return null;
  if (AppRoute.needsApiKey.contains(location)) return AppRoute.settings;
  return null;
}

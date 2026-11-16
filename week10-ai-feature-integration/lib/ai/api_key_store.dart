import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/failures.dart';

/// Penyimpanan API key Gemini.
///
/// Abstraksi ini dipisah dari implementasi supaya halaman Pengaturan dan
/// service AI bisa diuji tanpa menyentuh platform channel secure storage.
abstract interface class ApiKeyStore {
  /// Membaca kunci tersimpan, atau `null` bila belum pernah diisi.
  Future<String?> read();

  /// Menyimpan [value] (sudah di-trim) sebagai kunci aktif.
  Future<void> write(String value);

  /// Menghapus kunci aktif.
  Future<void> clear();
}

/// Implementasi berbasis `flutter_secure_storage`.
///
/// Secure storage memakai Keychain (iOS) dan EncryptedSharedPreferences
/// (Android), jadi kunci tidak tersimpan sebagai plaintext di `SharedPreferences`
/// yang bisa dibaca aplikasi lain pada perangkat yang di-root.
final class SecureApiKeyStore implements ApiKeyStore {
  SecureApiKeyStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'gemini_api_key';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() async {
    try {
      final value = await _storage.read(key: _key);
      if (value == null) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    } on Object catch (error) {
      throw StorageFailure('Gagal membaca API key: ${_describe(error)}');
    }
  }

  @override
  Future<void> write(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw const StorageFailure('API key tidak boleh kosong.');
    }
    try {
      await _storage.write(key: _key, value: trimmed);
    } on Object catch (error) {
      throw StorageFailure('Gagal menyimpan API key: ${_describe(error)}');
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } on Object catch (error) {
      throw StorageFailure('Gagal menghapus API key: ${_describe(error)}');
    }
  }

  String _describe(Object error) =>
      error.toString().replaceFirst('Exception: ', '');
}

/// Penyimpanan in-memory untuk unit test dan preview.
final class InMemoryApiKeyStore implements ApiKeyStore {
  InMemoryApiKeyStore([this._value]);

  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String value) async => _value = value.trim();

  @override
  Future<void> clear() async => _value = null;
}

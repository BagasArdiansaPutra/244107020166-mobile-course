/// Kesalahan yang sudah diterjemahkan menjadi pesan ramah pengguna.
///
/// Lapisan AI, penyimpanan kunci, dan izin perangkat melempar turunan
/// [Failure]; UI cukup menampilkan `failure.message` tanpa perlu tahu detail
/// teknis (HTTP status, exception plugin, dan sejenisnya).
sealed class Failure implements Exception {
  const Failure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// API key belum diisi atau tidak valid.
final class MissingApiKeyFailure extends Failure {
  const MissingApiKeyFailure()
    : super('API key Gemini belum diatur. Buka Pengaturan untuk mengisinya.');
}

/// Panggilan ke Gemini gagal (jaringan, kuota, atau respons kosong).
final class AiFailure extends Failure {
  const AiFailure(super.message);
}

/// Input pengguna tidak memenuhi syarat (mis. gambar terlalu besar).
final class InputFailure extends Failure {
  const InputFailure(super.message);
}

/// Izin kamera/mikrofon ditolak.
final class PermissionFailure extends Failure {
  const PermissionFailure(super.message);
}

/// Penyimpanan lokal (secure storage / prefs) gagal.
final class StorageFailure extends Failure {
  const StorageFailure(super.message);
}

/// Mengubah error apa pun menjadi [Failure] agar UI punya satu jalur.
///
/// Error yang sudah berupa [Failure] diteruskan apa adanya; sisanya dianggap
/// kegagalan AI karena hampir semua pemanggilan di aplikasi ini berujung ke
/// Gemini.
Failure failureFor(Object error) {
  if (error is Failure) return error;
  final text = error.toString().replaceFirst('Exception: ', '');
  return AiFailure(text.isEmpty ? 'Terjadi kesalahan tak terduga.' : text);
}

/// Pesan aman untuk ditampilkan di UI.
String messageFor(Object error) => failureFor(error).message;

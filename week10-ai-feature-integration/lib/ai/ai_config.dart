/// Konstanta konfigurasi integrasi Gemini.
///
/// Semua nilai yang mungkin berubah (nama model, batas panjang input, prompt
/// sistem) dikumpulkan di sini supaya tidak tersebar sebagai literal di
/// halaman. Tidak ada API key di file ini: kunci disimpan di secure storage.
abstract final class AiConfig {
  /// Model multimodal yang dipakai chat, OCR, dan speech.
  ///
  /// `gemini-2.5-flash` dipilih karena menerima teks + gambar dalam satu
  /// request dan latensinya cukup rendah untuk penggunaan interaktif.
  static const model = 'gemini-2.5-flash';

  /// Batas ukuran gambar yang dikirim ke model (byte).
  ///
  /// Di atas batas ini request ditolak lebih awal agar kuota tidak terbuang
  /// untuk payload yang pasti gagal.
  static const maxImageBytes = 4 * 1024 * 1024;

  /// Panjang maksimum pesan chat yang diterima dari input pengguna.
  static const maxChatChars = 2000;

  /// Panjang minimum API key yang dianggap masuk akal.
  ///
  /// Sengaja longgar (tidak mencocokkan prefix kunci Google) supaya format
  /// kunci baru dari Google AI Studio tetap diterima tanpa mengubah kode.
  static const minApiKeyLength = 20;

  static const chatSystemInstruction =
      'Anda asisten belajar untuk mahasiswa teknik informatika. '
      'Jawab dalam bahasa Indonesia, ringkas, dan sebutkan asumsi bila ada. '
      'Jika pertanyaan di luar topik perkuliahan, tetap jawab singkat.';

  static const ocrPrompt =
      'Ekstrak seluruh teks yang terlihat pada gambar ini. '
      'Pertahankan urutan baris, jangan menambahkan komentar atau ringkasan. '
      'Jika tidak ada teks, balas dengan "Tidak ada teks yang terbaca."';

  static const speechSummaryPrompt =
      'Ringkas transkrip berikut menjadi maksimal 5 poin. '
      'Gunakan bahasa Indonesia dan jangan mengarang informasi yang tidak ada.';
}

/// Apakah [key] cukup panjang untuk dicoba sebagai API key.
///
/// Fungsi murni supaya bisa diuji tanpa plugin secure storage.
bool looksLikeApiKey(String key) {
  final trimmed = key.trim();
  if (trimmed.length < AiConfig.minApiKeyLength) return false;
  return !trimmed.contains(RegExp(r'\s'));
}

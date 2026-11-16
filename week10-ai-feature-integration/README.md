# Week 10 — AI Feature Integration

Integrasi fitur AI (chat, OCR gambar, speech-to-text) ke aplikasi Flutter
memakai **Google Gemini** (`google_generative_ai`).

| | |
|---|---|
| Nama | Bagas Ardiansa Putra |
| NIM | 244107020166 |
| Kelas | TI-3D |
| Package | `week10_ai_feature_integration` |
| Folder laporan | `week10-ai-feature-integration/` |
| Model | `gemini-2.5-flash` (multimodal: teks + gambar) |
| Branch kerja | `main` |
| Status | selesai, belum di-commit |

---

## 1. Ringkasan fitur

| Fitur | Halaman | Yang dilakukan |
|---|---|---|
| Chat | `/chat` | Tanya jawab dengan riwayat percakapan sebagai konteks |
| OCR Gambar | `/ocr` | Ambil foto/galeri → Gemini vision → teks + tombol salin |
| Speech to Text | `/speech` | Rekam ucapan di perangkat → transkrip → ringkasan Gemini |
| Pengaturan | `/settings` | Simpan/hapus API key di secure storage |

| Home | Chat | Speech (ringkasan) |
|---|---|---|
| ![Home](screenshots/01-home.png) | ![Chat](screenshots/05-chat-percakapan.png) | ![Speech](screenshots/06-speech-ringkasan.png) |

| Pengaturan | OCR | Speech (awal) |
|---|---|---|
| ![Pengaturan](screenshots/02-settings.png) | ![OCR](screenshots/03-ocr.png) | ![Speech awal](screenshots/04-speech.png) |

---

## 2. Arsitektur

```
lib/
├── main.dart                 # entry point produksi
├── main_demo.dart            # harness screenshot (Gemini palsu, offline)
├── app.dart                  # MaterialApp.router + tema
├── router.dart               # GoRouter + guard API key
├── routes.dart               # konstanta path + aiGuardRedirect (fungsi murni)
├── core/
│   ├── theme.dart            # AppTheme.light/dark (Material 3)
│   └── failures.dart         # Failure: AiFailure, MissingApiKeyFailure, ...
├── ai/
│   ├── ai_config.dart        # nama model, batas input, prompt, looksLikeApiKey
│   ├── api_key_store.dart    # ApiKeyStore (secure storage + fake in-memory)
│   ├── gemini_service.dart   # GeminiService + GeminiAiService
│   └── ai_providers.dart     # provider DI + ChatNotifier
└── features/
    ├── home_page.dart
    ├── chat/chat_page.dart + widgets/
    ├── ocr/ocr_page.dart
    ├── speech/speech_page.dart
    └── settings/settings_page.dart
```

Alasan pemisahan:

- **`ai/` sebagai lapisan sendiri.** Semua pemanggilan Gemini, pembacaan API
  key, dan prompt ada di satu tempat. Halaman tidak pernah membuat
  `GenerativeModel` sendiri, sehingga mengganti model atau menambah retry
  hanya menyentuh satu file.
- **`GeminiService` berupa interface.** `GeminiAiService` memakai jaringan,
  `FakeGeminiService` dipakai unit test, dan `_DemoGeminiService` di
  `main_demo.dart` dipakai screenshot. Ketiganya lolos lewat tipe yang sama.
- **`routes.dart` bebas Flutter.** `aiGuardRedirect` adalah fungsi murni
  sehingga aturan pengalihan bisa diuji tanpa membangun widget atau router.

---

## 3. Keamanan API key

| Aspek | Implementasi |
|---|---|
| Penyimpanan | `flutter_secure_storage` (Keychain iOS / EncryptedSharedPreferences Android) |
| Bukan di kode | Tidak ada kunci di `lib/`, `pubspec.yaml`, maupun file konfigurasi |
| Bukan di git | `.env` di-ignore; tidak ada file kunci yang dibuat |
| Masking | Pengaturan hanya menampilkan 4 karakter awal dan 4 karakter akhir |
| Validasi | `looksLikeApiKey()` menolak kunci < 20 karakter atau mengandung spasi |
| Guard rute | Tanpa kunci, `/chat`, `/ocr`, `/speech` dialihkan ke `/settings` |

`SecureApiKeyStore` di `lib/ai/api_key_store.dart:25` men-trim nilai sebelum
disimpan, sehingga spasi hasil copy-paste tidak ikut tersimpan.

---

## 4. Langkah pengerjaan

### 4.1 Scaffolding platform

Folder awal hanya berisi tiga file Dart dan tidak punya `AndroidManifest.xml`,
`Info.plist`, maupun `web/index.html`. Scaffolding diregenerasi dengan:

```bash
flutter create --project-name week10_ai_feature_integration \
  --org id.ac.polinema --platforms=android,ios,web,windows --no-pub .
```

`lib/`, `pubspec.yaml`, dan `analysis_options.yaml` yang sudah ada
dipertahankan. Setelah itu `flutter_secure_storage` ditambahkan ke
`pubspec.yaml`.

### 4.2 Izin platform

| Platform | Perubahan |
|---|---|
| Android | `INTERNET`, `RECORD_AUDIO`, `uses-feature camera (required=false)`, label "AI Playground" |
| iOS | `NSCameraUsageDescription`, `NSMicrophoneUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSSpeechRecognitionUsageDescription` |

Izin kamera/galeri sebenarnya ditangani plugin `image_picker`; deklarasi di
`Info.plist` tetap wajib karena App Store menolak aplikasi tanpa alasan izin.

### 4.3 Lapisan AI

1. `ai_config.dart` — konstanta model, batas 4 MB gambar, 2000 karakter chat,
   prompt OCR/speech, dan `looksLikeApiKey`.
2. `api_key_store.dart` — interface + implementasi secure storage + fake.
3. `gemini_service.dart` — `chat`, `extractText`, `summarize`, dengan
   penerjemahan error (API key ditolak, kuota habis, jaringan mati).
4. `ai_providers.dart` — `apiKeyProvider`, `geminiServiceProvider` (nullable),
   `chatProvider` + `ChatNotifier`.

Contoh pemanggilan multimodal:

```dart
final content = Content.multi([
  TextPart(AiConfig.ocrPrompt),
  DataPart(mimeType, bytes),
]);
final response = await _model.generateContent([content]);
```

### 4.4 Halaman

- **Chat** — riwayat dikirim ulang sebagai `Content` dengan role `user`/`model`
  sehingga model punya konteks. Auto-scroll saat jumlah pesan berubah.
- **OCR** — `image_picker` dengan `maxWidth: 1600` dan `imageQuality: 85`
  sebelum dikirim, agar payload dan biaya token tetap kecil.
- **Speech** — `speech_to_text` 7.x (`SpeechListenOptions`, `ListenMode.dictation`,
  `localeId: 'id_ID'`). Audio diproses di perangkat; hanya transkrip yang
  dikirim ke Gemini untuk diringkas.
- **Pengaturan** — simpan/hapus kunci, status `Tersimpan: xxxx...yyyy`
  (hanya 4 karakter awal dan akhir), info model, dan catatan privasi.

### 4.5 Guard rute

```dart
// lib/routes.dart:21
String? aiGuardRedirect({required bool aiReady, required String location}) {
  if (aiReady) return null;
  if (AppRoute.needsApiKey.contains(location)) return AppRoute.settings;
  return null;
}
```

`router.dart` memanggil fungsi ini di `redirect`. `refreshListenable` dibuat
dari `ValueNotifier<int>` karena status API key adalah `AsyncValue` (bukan
`Listenable`), sehingga GoRouter perlu dipicu manual saat nilainya berubah.

---

## 5. Pengujian

```text
$ flutter analyze
No issues found! (ran in 15.2s)

$ dart format --output=none --set-exit-if-changed .
Formatted 24 files (0 changed)

$ flutter test
00:11 +20: All tests passed!
```

| Analyze | Format | Test |
|---|---|---|
| ![Analyze](screenshots/07-analyze.png) | ![Format](screenshots/08-format.png) | ![Test](screenshots/09-test.png) |

Output lengkap: `docs/metrics/analyze-output.txt`,
`docs/metrics/format-output.txt`, `docs/metrics/test-output.txt`.

Sebaran 20 test:

| File | Test | Cakupan |
|---|---:|---|
| `test/ai_config_test.dart` | 4 | `looksLikeApiKey` (valid, pendek, spasi, trim) |
| `test/api_key_store_test.dart` | 4 | fake store + `ApiKeyNotifier` (build/save/clear) |
| `test/chat_notifier_test.dart` | 5 | kirim pesan, riwayat sebagai konteks, error, tanpa kunci, clear |
| `test/routes_test.dart` | 3 | guard rute dengan/tanpa API key |
| `test/widget_test.dart` | 4 | Home, banner, pengalihan ke Pengaturan, simpan kunci |

Test tidak menyentuh jaringan: `geminiServiceProvider` di-override dengan
`FakeGeminiService` (`test/support/fake_gemini.dart`) dan `apiKeyStoreProvider`
dengan `InMemoryApiKeyStore`.

---

## 6. Cara menjalankan

```bash
cd week10-ai-feature-integration
flutter pub get
flutter analyze
dart format --output=none --set-exit-if-changed .
flutter test
flutter run          # pilih device Android/iOS/Chrome
```

Lalu:

1. Buka **Pengaturan**, tempel API key dari
   [Google AI Studio](https://aistudio.google.com/app/apikey).
2. Tekan **Simpan** sampai status berubah menjadi `Tersimpan: xxxx...yyyy`
   (hanya 4 karakter awal dan akhir yang ditampilkan).
3. Kembali ke Home dan coba **Chat**, **OCR Gambar**, atau **Speech to Text**.

Catatan platform:

- OCR dan speech butuh perangkat sungguhan/emulator dengan kamera dan
  mikrofon. Di Chrome, `image_picker` membuka file dialog dan
  `speech_to_text` memakai Web Speech API.
- Tanpa API key aplikasi tetap bisa dibuka; fitur AI akan mengarahkan ke
  Pengaturan (lihat `screenshots/01-home.png` untuk banner peringatan).

### Reproduksi screenshot

```bash
# 1. build harness demo (API key + Gemini palsu, tanpa jaringan)
flutter build web -t lib/main_demo.dart

# 2. sajikan build
python -m http.server 8099 --bind 127.0.0.1 --directory build/web

# 3. jalankan Chrome dengan remote debugging, lalu ambil screenshot
chrome --headless=new --remote-debugging-port=9222 --user-data-dir=<tmp>
node tool/capture_screens.js http://127.0.0.1:8099/ screenshots

# 4. render output terminal menjadi PNG
python tool/render_terminal.py
```

`lib/main_demo.dart` adalah harness, bukan kode produksi: ia menyuntikkan
`InMemoryApiKeyStore` dan `_DemoGeminiService` lewat `ProviderScope`
overrides, sehingga screenshot percakapan bisa diambil tanpa memanggil
Gemini dan tanpa membakar kuota.

---

## 7. Kendala dan keputusan

| Kendala | Keputusan |
|---|---|
| Scaffolding platform tidak ada | Regenerasi dengan `flutter create`, file Dart lama dipertahankan |
| API key tidak boleh di kode | `flutter_secure_storage` + guard rute + masking |
| Test tidak boleh memanggil jaringan | `GeminiService` berupa interface; fake dipakai di test dan demo |
| `AsyncValue` bukan `Listenable` | `ValueNotifier<int>` sebagai `refreshListenable` GoRouter |
| Model bisa mengembalikan teks kosong | `_run()` melempar `AiFailure` bila `response.text` null/kosong |
| Error plugin berbeda per platform | `failureFor()` menormalkan semua error ke satu tipe `Failure` |
| `image_picker` bisa mengirim gambar besar | `maxWidth: 1600`, `imageQuality: 85`, dan batas 4 MB di service |

---

## 8. Refleksi

**Apa yang paling berisiko dari integrasi AI di aplikasi mobile?**
Bukan panggilan API-nya, melainkan tiga hal di sekitarnya: kunci yang bocor,
biaya/kuota yang tidak terkendali, dan UI yang tidak siap saat model gagal.
Karena itu kunci disimpan di secure storage dan tidak pernah ditulis ke kode,
input dibatasi sebelum dikirim, dan setiap kegagalan punya pesan yang bisa
ditindaklanjuti (bukan `Exception: ...` mentah).

**Mengapa service dibuat interface, bukan kelas konkret?**
Supaya lapisan presentasi bisa diuji tanpa jaringan. Dengan `GeminiService`
sebagai interface, 20 test berjalan dalam ~11 detik, deterministik, dan tidak
menghabiskan kuota. Pola yang sama dipakai untuk screenshot: `main_demo.dart`
mengganti service dengan versi offline.

**Apa trade-off yang diambil?**
- Menyimpan riwayat chat di memori membuat percakapan hilang saat aplikasi
  ditutup, tetapi menghindari penyimpanan data percakapan di disk.
- `maxWidth: 1600` menurunkan kualitas gambar untuk teks yang sangat kecil,
  tetapi menjaga payload tetap di bawah batas dan menghemat token.
- Guard rute murni menambah satu file (`routes.dart`), tetapi membuat aturan
  pengalihan bisa diuji tanpa widget test.

**Kalau dilanjutkan, apa berikutnya?**
Streaming respons (`generateContentStream`) agar jawaban muncul bertahap,
penyimpanan riwayat chat terenkripsi, dan pemilihan model di Pengaturan
(mis. `gemini-2.5-flash` vs `gemini-2.5-pro`).

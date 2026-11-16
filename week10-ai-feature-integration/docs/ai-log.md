# AI Log — Week 10 (AI Feature Integration)

Catatan pemakaian AI saat membangun integrasi Gemini. Ditulis apa adanya agar
setiap klaim bisa diaudit: prompt yang dipakai, output yang diterima, dan
bagian yang harus diperbaiki manual.

- Tanggal: 16 November 2026
- Author: Bagas Ardiansa Putra (244107020166)
- Project: `week10_ai_feature_integration`
- Model yang diintegrasikan: `gemini-2.5-flash`

---

## 1. Prompt inti (formula 5 slot)

```text
Peran: senior Flutter engineer yang paham Riverpod 3 dan GoRouter 18.
Konteks: project week10_ai_feature_integration (Flutter 3.47.2, Dart 3.13).
Folder lib/ baru berisi main.dart, app.dart, router.dart; folder
lib/ai, lib/core, lib/features/{chat,ocr,speech,settings} masih kosong.
Dependency sudah ada: google_generative_ai 0.4.7, image_picker,
speech_to_text 7.5, shared_preferences.
Tugas: implementasi 4 fitur AI (chat, OCR, speech, settings API key)
dengan arsitektur feature-first.
Batas:
- API key TIDAK boleh ditulis di kode; pakai secure storage.
- Widget tidak boleh membuat GenerativeModel langsung.
- Setiap layanan AI harus berupa interface agar bisa di-fake saat test.
- Jangan tambahkan dependency baru selain flutter_secure_storage.
Output: daftar file + isi kode + 5 test case + cara verifikasi.
```

### 1.1 Pemetaan slot

| Slot | Isi |
|---|---|
| Peran | senior Flutter engineer (Riverpod 3, GoRouter 18) |
| Konteks | struktur `lib/` yang ada, dependency nyata dari `pubspec.lock` |
| Tugas | 4 fitur AI + lapisan service |
| Batas | tanpa kunci di kode, service ber-interface, tanpa dependency baru |
| Output | file + kode + 5 test + cara verifikasi |

### 1.2 Buruk vs baik

```text
BURUK : "buatkan aplikasi AI yang lengkap"
BAIK  : "Implementasi 4 fitur AI. API key di secure storage, bukan di kode.
         Service harus interface supaya bisa di-fake. Test tidak boleh
         memanggil jaringan."
```

Yang membuat prompt ini bisa diverifikasi: batasnya bisa dibuktikan salah.
"Tidak ada API key di kode" bisa diperiksa dengan `grep -r "AIza" lib/`, dan
"service ber-interface" bisa diperiksa dengan melihat `abstract interface class
GeminiService`.

---

## 2. Konteks yang ditempel (dan yang tidak)

Disertakan:

- Struktur folder `lib/` yang sebenarnya (hasil `Get-ChildItem -Recurse`).
- Isi `pubspec.yaml` dan versi package dari `pubspec.lock`.
- Tiga file yang sudah ada: `main.dart`, `app.dart`, `router.dart`.
- Pola secure storage dari Week 6 (`week6_authentication_security_fcm/lib/data/token_store.dart`).
- Pola harness profiling dari Week 11 (`lib/main_perf.dart`).

Tidak disertakan:

| Disertakan | Tidak disertakan |
|---|---|
| Struktur folder + versi package | API key asli / token apa pun |
| Kontrak `GeminiService` | Seluruh isi repo (10 project) |
| Contoh `token_store.dart` dari Week 6 | Screenshot layar penuh |
| Signature API `google_generative_ai` (dibaca dari pub cache) | File `.env` |

Pengecekan bahwa tidak ada secret yang ikut:

```bash
$ grep -r "AIza" lib/ pubspec.yaml
# (kosong)
```

---

## 3. Halusinasi AI yang tertangkap

Saat meminta implementasi OCR, output pertama memakai API yang tidak ada pada
`google_generative_ai` 0.4.7:

| Simbol yang diklaim AI | Kenyataan di package |
|---|---|
| `model.generateContentFromImage(bytes)` | tidak ada |
| `Content.image(bytes)` | tidak ada; yang benar `Content.multi([TextPart, DataPart])` |
| `response.outputText` | tidak ada; yang benar `response.text` |
| `ChatSession.sendMessageStream` sebagai `Future` | di package berupa stream (`sendMessageStream` → `Stream`) |

Verifikasi dilakukan dengan membaca langsung sumber package:

```bash
$ grep -n "static Content" \
    "$LOCALAPPDATA/Pub/Cache/hosted/pub.dev/google_generative_ai-0.4.7/lib/src/content.dart"
35:  static Content text(String text) => Content('user', [TextPart(text)]);
37:  static Content data(String mimeType, Uint8List bytes) =>
38:      Content('user', [DataPart(mimeType, bytes)]);
39:  static Content multi(Iterable<Part> parts) => Content('user', [...parts]);
```

Setelah diperbaiki, kode memakai `Content.multi([TextPart(...), DataPart(...)])`
(`lib/ai/gemini_service.dart:81`) dan `response.text`
(`lib/ai/gemini_service.dart:106`).

Halusinasi kedua: AI menyarankan menyimpan API key di `SharedPreferences`
"supaya lebih sederhana". Ini ditolak karena `SharedPreferences` menyimpan
plaintext XML yang bisa dibaca pada perangkat yang di-root; kunci tetap di
`flutter_secure_storage`.

---

## 4. Verifikasi 6 langkah

| # | Langkah | Hasil |
|---|---|---|
| 1 | Baca tiap baris, tandai yang belum dipahami | 4 simbol asing → dicurigai (lihat bagian 3) |
| 2 | Cek import: `ai/` tidak boleh impor `flutter/material.dart` | `gemini_service.dart` & `ai_config.dart` bersih dari Flutter |
| 3 | Cek API: tiap method benar ada di package | 4 klaim salah → ditulis ulang manual |
| 4 | `flutter analyze` sampai nol issue | `No issues found!` |
| 5 | Minimal 1 test sukses + 1 test gagal | 20 test: sukses (kirim pesan, simpan kunci) + gagal (kunci pendek, tanpa kunci) |
| 6 | Jalankan aplikasi nyata | Home, Pengaturan, Chat, OCR, Speech dirender (`screenshots/01`–`06`) |

---

## 5. Perbaikan manual setelah output AI

| Bagian | Output AI | Perbaikan |
|---|---|---|
| OCR payload | `Content.image(bytes)` | `Content.multi([TextPart, DataPart])` |
| Baca hasil | `response.outputText` | `response.text` dengan cek null/kosong |
| Penyimpanan kunci | `SharedPreferences` | `flutter_secure_storage` |
| Guard rute | `if (!ready) return '/settings'` di semua rute | `aiGuardRedirect` hanya untuk `/chat`, `/ocr`, `/speech` |
| Test | widget test memanggil Gemini asli | `geminiServiceProvider.overrideWithValue(FakeGeminiService())` |

---

## 6. Review AI atas kode sendiri

Diminta review singkat, AI memberi tiga temuan:

| # | Temuan | Keputusan |
|---|---|---|
| S1 | `geminiServiceProvider` melempar exception saat key kosong | **Diterima** — diubah menjadi nullable + banner di Home |
| S2 | `ChatNotifier` bisa mengirim dua request bersamaan | **Diterima** — ditambah `if (state.sending) return;` |
| S3 | Sebaiknya semua halaman memakai `ConsumerStatefulWidget` | **Ditolak** — Home/Pengaturan tidak butuh state lokal; `ConsumerWidget` lebih murah |

---

## 7. Bukti akhir

```text
$ flutter analyze
No issues found! (ran in 15.2s)

$ dart format --output=none --set-exit-if-changed .
Formatted 24 files (0 changed)

$ flutter test
00:11 +20: All tests passed!
```

Screenshot: `screenshots/07-analyze.png`, `08-format.png`, `09-test.png`.
Output mentah: `docs/metrics/`.

# 244107020166 — Mobile Programming Course

Repository tugas mata kuliah **Pemrograman Mobile** (semester 5).
Setiap minggu disimpan dalam foldernya sendiri agar riwayat perubahan mudah
diaudit dan setiap project dapat dijalankan/diuji secara terpisah.

| | |
|---|---|
| Nama | Bagas Ardiansa Putra |
| NIM | 244107020166 |
| Kelas | TI-3D |
| Flutter | 3.47.2 (stable) / Dart 3.13.2 |
| Branch kerja | `main` (laporan + fitur Week 8–11) |

## Daftar project

| Minggu | Folder | Fokus |
|---|---|---|
| 1 | `week1-mobile-development-ecosystem-flutter-refresh` | Ekosistem Flutter, widget tree dasar |
| 2 | `week2_responsive_dashboard` | Layout responsif (breakpoint) |
| 3 | `week3_navigation`, `week3_todo` | Navigasi `go_router`, state todo |
| 4 | `week4_api` | Konsumsi REST API, pagination, detail |
| 5 | `week5_local_storage_offline_first` | SQLite, dirty flag, sync, cache-first, `shared_preferences` |
| 6 | `week6_authentication_security_fcm` | Login + token aman, refresh 401, deep link, FCM |
| 7 | `week7_clean_architecture` | Refactor feature-first (`presentation → domain ← data`) |
| 8 | `week8_mid-project-review` | Hygiene branch/commit, PR, peer review, static analysis |
| 9 | `week9_ai-assisted-development` | AI-assisted search notes + verifikasi halusinasi AI |
| 10 | `week10-ai-feature-integration` | Integrasi Gemini: chat, OCR vision, speech-to-text, API key aman |
| 11 | `11-week-11-performance-optimization` | Profiling + optimasi performa `campus_notify` |

## Laporan Minggu 8 — Mid Project Review

Laporan lengkap beserta screenshot ada di
**[`week8_mid-project-review/README.md`](week8_mid-project-review/README.md)**.

Cakupannya:

1. **Audit riwayat** — `git log --oneline -15`, `git branch -a`, `git status`
   beserta daftar masalah yang ditemukan
   ([`screenshots/01-audit.png`](week8_mid-project-review/screenshots/01-audit.png)).
2. **Branch kerja yang benar** — `develop` dibuat sekali dari `main`, lalu
   `feat/notes-validation` dari `develop`, commit logis via `git add -p`
   ([`02-develop.png`](week8_mid-project-review/screenshots/02-develop.png),
   [`04-add-p.png`](week8_mid-project-review/screenshots/04-add-p.png),
   [`05-commit-push.png`](week8_mid-project-review/screenshots/05-commit-push.png)).
3. **Perbaikan pesan commit lama** — tabel sebelum/sesudah 5 commit di
   [`docs/review-checklist.md`](week8_mid-project-review/docs/review-checklist.md).
4. **PR kecil + peer review + AI review** — `docs/pr-notes-validation.md`,
   `docs/peer-review-notes-validation.md`, `docs/ai-review-vs-keputusan.md`.
5. **Static analysis** — `flutter analyze`, `dart format`, `flutter test` hijau
   di week5, week6, week7 (8 + 19 + 24 = 51 test).

| Audit | Riwayat branch | CI |
|---|---|---|
| ![Audit](week8_mid-project-review/screenshots/01-audit.png) | ![Graph](week8_mid-project-review/screenshots/13-graph.png) | ![CI](week8_mid-project-review/screenshots/11-ci.png) |

## Laporan Minggu 9 — AI-Assisted Development

Laporan lengkap: **[`week9_ai-assisted-development/README.md`](week9_ai-assisted-development/README.md)**.

Fitur: **pencarian judul catatan + empty state** di
`week5_local_storage_offline_first`, dikerjakan dengan bantuan AI lalu
diverifikasi ketat.

1. **Prompt 5 slot** (peran, konteks, tugas, batas, output) + konteks tanpa secret
   — `docs/ai-log.md`.
2. **Halusinasi AI tertangkap** — AI mengarang `searchResultsProvider`,
   `NotesNotifier.searchNotes()`, dan `domain/note_search_usecase.dart`;
   `flutter analyze` keluar dengan exit `1`.
3. **Test merah membuktikan bug** — `startsWith` peka huruf (5 test merah) dan
   field pencarian tidak ikut kosong (`Expected: empty` / `Actual: 'zzz-tak-ada'`).
4. **Refactor** — `build()` 76 → 31 baris; filter dipindah ke fungsi murni
   `lib/core/note_search.dart`.
5. **Review AI** — 2 temuan diterima (S1, S2), 1 ditolak beralasan (S3).

| Daftar + cari | Hasil | Empty state |
|---|---|---|
| ![Daftar](week9_ai-assisted-development/screenshots/01-search-list.png) | ![Hasil](week9_ai-assisted-development/screenshots/02-search-hasil.png) | ![Empty](week9_ai-assisted-development/screenshots/03-search-empty.png) |

Bukti mesin (`week5_local_storage_offline_first`): `flutter analyze` →
No issues found! · `dart format` → 26 files (0 changed) · `flutter test` →
**20** test hijau.

## Laporan Minggu 10 — AI Feature Integration

Laporan lengkap: **[`week10-ai-feature-integration/README.md`](week10-ai-feature-integration/README.md)**.

Empat fitur AI memakai **Google Gemini** (`gemini-2.5-flash`):

1. **Chat** — riwayat percakapan dikirim ulang sebagai konteks.
2. **OCR gambar** — `image_picker` → Gemini vision → teks + tombol salin.
3. **Speech to text** — `speech_to_text` di perangkat → ringkasan Gemini.
4. **Pengaturan** — API key di `flutter_secure_storage` (bukan di kode),
   guard rute mengarahkan ke sini selama kunci belum ada.

| Home | Chat | Speech (ringkasan) |
|---|---|---|
| ![Home](week10-ai-feature-integration/screenshots/01-home.png) | ![Chat](week10-ai-feature-integration/screenshots/05-chat-percakapan.png) | ![Speech](week10-ai-feature-integration/screenshots/06-speech-ringkasan.png) |

Bukti mesin (`week10-ai-feature-integration`): `flutter analyze` →
No issues found! · `dart format` → 24 files (0 changed) · `flutter test` →
**20** test hijau.

## Laporan Minggu 11 — Optimasi Performa

Laporan lengkap: **[`11-week-11-performance-optimization/README.md`](11-week-11-performance-optimization/README.md)**.

Project `campus_notify` (Minggu 7) diprofile lalu dioptimalkan. Angka diambil
dari `docs/metrics/*.json` dan grafik dirender ulang dari file yang sama.

| Metrik | Before | After | Perubahan |
|---|---:|---:|---:|
| Rata-rata build | 403,51 ms | **2,50 ms** | **-99,4%** |
| Rata-rata raster | 45,72 ms | **0,87 ms** | **-98,1%** |
| Frame jank | 34 / 45 (75,6%) | **0 / 319 (0%)** | **-34 frame** |
| Request (skenario) | 6 | **2** | -66,7% |
| Heap sesudah 5x navigasi | 375,1 MB | **20,2 MB** | **-94,6%** |
| Pertumbuhan heap | +233,9 MB | **+0,7 MB** | leak teratasi |

| Baseline frame timeline | After frame timeline |
|---|---|
| ![Before profile](11-week-11-performance-optimization/screenshots/before-profile.png) | ![After profile](11-week-11-performance-optimization/screenshots/after-profile.png) |

Bukti mesin (`11-week-11-performance-optimization`): `flutter analyze` →
No issues found! · `dart format` → 37 files (0 changed) · `flutter test` →
**29** test hijau.

## Cara menjalankan

```bash
git clone https://github.com/BagasArdiansaPutra/244107020166-mobile-course.git
cd 244107020166-mobile-course
git checkout main

cd week5_local_storage_offline_first
flutter pub get
flutter run
```

Tiga pemeriksaan wajib sebelum minta review (ulangi di tiap folder project):

```bash
flutter analyze
dart format --output=none --set-exit-if-changed .
flutter test
```

## Konvensi commit

Format `tipe(scope): ringkasan imperatif`, tipe dari
`feat|fix|refactor|test|docs|chore|ci`. Satu commit = satu perubahan logis
(gunakan `git add -p`), branch hidup < 3 hari, selalu bercabang dari `develop`,
dan `main` tidak pernah di-commit langsung.

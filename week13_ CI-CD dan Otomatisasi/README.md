# Jobsheet #13 - CI/CD dan Otomatisasi

| | |
|---|---|
| Nama | Bagas Ardiansa Putra |
| NIM | 244107020166 |
| Kelas | TI-3D |
| Mata kuliah | Pemrograman Mobile |
| Flutter | 3.47.2 (stable) / Dart 3.13.2 |
| Nama package | `week13_ci_cd_dan_otomatisasi` |
| Branch kerja | `main` |
| Root repository | `D:/pemmob/244107020166-mobile-course` |
| Folder project | `week13_ CI-CD dan Otomatisasi` |

> Catatan: seluruh pengerjaan dilakukan di branch `main` secara lokal. Belum ada
> `git push` dan belum ada tag yang dibuat. Bukti run GitHub Actions diisi
> setelah pemilik repository melakukan push.

## 1. Tujuan

1. Memahami perbedaan Continuous Integration (CI) dan Continuous Delivery/Deployment (CD).
2. Membuat workflow GitHub Actions yang otomatis memeriksa format, analyzer, dan test.
3. Membangun APK dan AAB release secara otomatis lalu menyimpannya sebagai artefak.
4. Menerapkan prinsip keamanan: permission minimum, secret tidak masuk log, dan
   keystore tidak masuk repository.
5. Mendokumentasikan versi, bukti eksekusi, dan risiko yang masih perlu ditangani
   sebelum rilis.

## 2. Struktur Folder dan File

```text
244107020166-mobile-course/
├── .github/
│   └── workflows/
│       ├── ci.yml                 # workflow lama (matrix beberapa minggu), tidak diubah
│       └── flutter-ci.yml         # BARU: workflow CI/CD Jobsheet #13
├── .gitignore                     # BARU: pengaman secret di level root repository
└── week13_ CI-CD dan Otomatisasi/ # root project Flutter Week 13
    ├── android/
    │   └── gradle.properties      # DIUBAH: heap Gradle diturunkan agar tidak kehabisan memori
    ├── lib/
    │   ├── in_memory_task_repository.dart
    │   ├── is_valid_task_title.dart
    │   ├── main.dart
    │   ├── task_list_page.dart
    │   ├── task_repository.dart
    │   └── task_service.dart
    ├── test/
    │   ├── is_valid_task_title_test.dart
    │   ├── regression_whitespace_title_test.dart
    │   ├── task_list_page_test.dart
    │   ├── task_service_test.dart
    │   └── support/fake_task_repository.dart
    ├── screenshots/               # output teks + slot screenshot manual
    ├── analysis_options.yaml
    ├── pubspec.yaml               # version: 1.0.0+1 (tidak diubah)
    └── README.md                  # laporan ini
```

Workflow **wajib** berada di `.github/workflows/` pada root repository agar
terbaca GitHub Actions. Karena project Flutter berada di subfolder, workflow
memakai `defaults.run.working-directory` dan path artefak diberi prefix folder
project. Penjelasan lengkap ada di Langkah 2.

## 3. Lingkungan Pemeriksaan

| Item | Nilai |
|---|---|
| `git rev-parse --show-toplevel` | `D:/pemmob/244107020166-mobile-course` |
| Branch aktif | `main` |
| HEAD saat pemeriksaan awal | `7af578417cc77083cbabc3c35e98d14a5ef28e5c` |
| Flutter | 3.47.2 stable |
| Dart | 3.13.2 |
| Android SDK | 36.0.0, platform android-37.0, build-tools 36.0.0 |
| Java untuk Gradle | Android Studio JBR 25 |
| `flutter doctor` | Android license status **unknown**, tetapi build release berhasil |
| Versi aplikasi (`pubspec.yaml`) | `1.0.0+1` |

Output lengkap: [`screenshots/00-environment-output.txt`](screenshots/00-environment-output.txt)

![Lingkungan Flutter, branch, dan versi](screenshots/01-environment.png)

## 4. Langkah Pengerjaan

### Langkah 1 - Memahami CI/CD dan Alur Pipeline

**CI (Continuous Integration)** adalah praktik menggabungkan perubahan kode
sesering mungkin ke branch utama, lalu setiap perubahan otomatis diperiksa
(format, analyzer, test, build). Tujuannya menemukan masalah lebih awal sebelum
dikonsumsi orang lain. **CD** melanjutkan CI: *Continuous Delivery* menjaga
aplikasi selalu siap dirilis (artefak valid + approval manual), sedangkan
*Continuous Deployment* mengirim ke pengguna secara otomatis tanpa approval.
Jobsheet ini berfokus pada CI + penyimpanan artefak (delivery), **bukan**
deployment otomatis ke Play Store.

Alur pipeline:

```mermaid
flowchart LR
    A[Commit / Pull Request ke main] --> B[GitHub Actions membuat run]
    B --> C[Runner ubuntu-latest checkout source]
    C --> D[Setup Flutter stable + cache]
    D --> E[flutter pub get]
    E --> F[dart format --set-exit-if-changed]
    F --> G[flutter analyze --fatal-infos]
    G --> H[flutter test --coverage]
    H --> I[flutter build apk --release]
    I --> J[flutter build appbundle --release]
    J --> K[Upload artifact android-builds, 7 hari]
    F -. gagal .-> X[Job merah, tidak ada artefak]
    G -. gagal .-> X
    H -. gagal .-> X
```

**Event `push` vs `pull_request`:**

- `push` ke `main` menjalankan workflow pada commit yang sudah masuk branch utama.
- `pull_request` ke `main` menjalankan workflow pada kode usulan **sebelum** di-merge,
  sehingga masalah terlihat di PR.
- `workflow_dispatch` memungkinkan menjalankan manual dari tab Actions.

**Permission minimum dan fork:** workflow hanya butuh membaca isi repository,
maka dipakai `permissions: contents: read`. Ini membatasi token `GITHUB_TOKEN`
agar tidak bisa menulis/mengubah repository. PR dari fork **tidak** mendapat
akses GitHub Secrets karena kode dari fork tidak dipercaya; karena itu workflow
ini sengaja tidak bergantung pada secret apa pun untuk pemeriksaan dan build.
Keystore produksi juga tidak boleh dipakai di workflow `pull_request`.

### Langkah 2 - Workflow CI Flutter

File: [`../.github/workflows/flutter-ci.yml`](../.github/workflows/flutter-ci.yml)

```yaml
name: Flutter CI

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]
  workflow_dispatch:

permissions:
  contents: read

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

jobs:
  test-and-build:
    name: Test and build Android artifacts
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: "week13_ CI-CD dan Otomatisasi"

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Set up Flutter
        uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true

      - name: Get dependencies
        run: flutter pub get

      - name: Check formatting
        run: dart format --output=none --set-exit-if-changed .

      - name: Analyze
        run: flutter analyze --fatal-infos

      - name: Test with coverage
        run: flutter test --coverage

      - name: Build release APK
        run: flutter build apk --release

      - name: Build release AAB
        run: flutter build appbundle --release

      - name: Upload Android builds
        uses: actions/upload-artifact@v4
        with:
          name: android-builds
          path: |
            week13_ CI-CD dan Otomatisasi/build/app/outputs/flutter-apk/app-release.apk
            week13_ CI-CD dan Otomatisasi/build/app/outputs/bundle/release/app-release.aab
          if-no-files-found: error
          retention-days: 7
```

**Penyesuaian karena project di subfolder:**

- `defaults.run.working-directory: "week13_ CI-CD dan Otomatisasi"` membuat semua
  step `run` dieksekusi di folder project, bukan di root repository.
- `actions/upload-artifact` memakai `with.path` yang **tidak** mengikuti
  `working-directory`. Karena itu path artefak ditulis lengkap dari root
  workspace: `week13_ CI-CD dan Otomatisasi/build/...`.
- Nama branch pada workflow sudah `main`, cocok dengan branch aktif.

**Verifikasi fresh checkout:** template Flutter mengabaikan `gradlew`,
`gradlew.bat`, dan `gradle/wrapper/gradle-wrapper.jar`. Untuk memastikan build
di runner tetap bekerja, ketiga file tersebut dihapus sementara lalu
`flutter build apk --release` dijalankan. Flutter membuat ulang ketiganya dan
build berhasil (exit 0). Bukti:
[`16-fresh-checkout-wrapper-test-output.txt`](screenshots/16-fresh-checkout-wrapper-test-output.txt).

**Perintah lokal yang dijalankan (sama persis dengan workflow):**

```bash
cd "week13_ CI-CD dan Otomatisasi"
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --coverage
```

Hasil:

| Perintah | Hasil | Bukti |
|---|---|---|
| `flutter pub get` | Berhasil, dependency terselesaikan | [`01-pub-get-output.txt`](screenshots/01-pub-get-output.txt) |
| `dart format --output=none --set-exit-if-changed .` | `0 changed`, exit 0 | [`02-format-check-output.txt`](screenshots/02-format-check-output.txt) |
| `flutter analyze --fatal-infos` (awal) | **Gagal**, 37 issue | [`03-analyze-before-fix-output.txt`](screenshots/03-analyze-before-fix-output.txt) |
| `flutter analyze --fatal-infos` (setelah perbaikan) | `No issues found!`, exit 0 | [`04-analyze-after-fix-output.txt`](screenshots/04-analyze-after-fix-output.txt) |
| `flutter test --coverage` | **19 test lulus**, coverage dibuat | [`06-test-coverage-output.txt`](screenshots/06-test-coverage-output.txt) |

**Masalah nyata yang ditemukan dan diperbaiki:** file test yang diadaptasi dari
Week 12 masih mengimpor
`package:week12_pengujian_dan_jaminan_kualitas/...`. Analyzer melaporkan 37 issue
(`uri_does_not_exist`, `undefined_function`, `depend_on_referenced_packages`).
Akar masalahnya adalah nama package pada project Week 13 berbeda. Import di lima
file test diganti menjadi `package:week13_ci_cd_dan_otomatisasi/...`. Pemeriksaan
format, analyze, dan test tidak dilonggarkan.

![Workflow Flutter CI di editor](screenshots/02-workflow-file.png)

![Format dan pub get lolos](screenshots/03-pub-get-format.png)

![Analyzer gagal sebelum perbaikan import](screenshots/04-analyze-before-fix.png)

![Analyzer bersih setelah perbaikan](screenshots/05-analyze-after-fix.png)

![Semua test lulus dan coverage dibuat](screenshots/06-test-coverage.png)

### Langkah 3 - Membangun dan Menyimpan APK/AAB

Step build ditambahkan **setelah** test pada job yang sama:

```yaml
      - name: Build release APK
        run: flutter build apk --release

      - name: Build release AAB
        run: flutter build appbundle --release

      - name: Upload Android builds
        uses: actions/upload-artifact@v4
        with:
          name: android-builds
          path: |
            week13_ CI-CD dan Otomatisasi/build/app/outputs/flutter-apk/app-release.apk
            week13_ CI-CD dan Otomatisasi/build/app/outputs/bundle/release/app-release.aab
          if-no-files-found: error
          retention-days: 7
```

**Hasil build lokal:**

| Artefak | Path | Ukuran | SHA-256 |
|---|---|---|---|
| APK release | `build/app/outputs/flutter-apk/app-release.apk` | 45,72 MB (47.937.724 byte) | `91584B8EF305C3B9AA49C20875E21EC879495E41120EBC512D106D7F249A9CF5` |
| AAB release | `build/app/outputs/bundle/release/app-release.aab` | 45,24 MB (47.438.024 byte) | `220D35AD96BB3CF617CB70B265AA49B62853F1BB3E29F50BA20266FB98CEF7EE` |

Bukti: [`07-build-apk-output.txt`](screenshots/07-build-apk-output.txt),
[`09-build-appbundle-after-fix-output.txt`](screenshots/09-build-appbundle-after-fix-output.txt),
[`10-artifact-info-output.txt`](screenshots/10-artifact-info-output.txt).

**Kendala build AAB dan perbaikannya:** build APK berhasil, tetapi build AAB
pertama gagal karena Gradle daemon tiba-tiba berhenti
(`Gradle build daemon disappeared unexpectedly`) dan log menyebut adanya
`JVM crash log`. Konfigurasi awal `android/gradle.properties` meminta heap
`-Xmx8G -XX:MaxMetaspaceSize=4G` pada mesin dengan RAM 7,7 GB, sehingga
kemungkinan besar proses kehabisan memori. Nilai diubah menjadi
`-Xmx3G -XX:MaxMetaspaceSize=1G -XX:ReservedCodeCacheSize=512m`; setelah itu
AAB berhasil dibangun. Log kegagalan asli tetap disimpan di
[`08-build-appbundle-failed-output.txt`](screenshots/08-build-appbundle-failed-output.txt).

**APK vs AAB:**

- **APK** adalah paket yang bisa langsung diinstal di perangkat/emulator. Cocok
  untuk uji internal, demo, atau distribusi di luar Play Store.
- **AAB** adalah format distribusi Google Play. Play Store menurunkan APK yang
  dioptimalkan per perangkat dari AAB. AAB tidak diinstal langsung.
- Build sukses **tidak otomatis siap publikasi**. Signing release, konfigurasi
  package/version, izin, kebijakan privasi, dan uji di perangkat nyata tetap
  harus ditinjau. Workflow ini **tidak mengunggah apa pun ke Play Store**.
- Tanpa konfigurasi signing, Flutter memakai **debug signing** untuk build
  release. Ini hanya layak untuk uji internal, bukan untuk Play Store.

![Build APK release berhasil](screenshots/07-build-apk.png)

![Build AAB gagal (Gradle daemon berhenti)](screenshots/08-build-appbundle-failed.png)

![Build AAB berhasil setelah perbaikan heap Gradle](screenshots/09-build-appbundle-fixed.png)

![Ukuran dan hash artefak lokal](screenshots/10-artifacts-local.png)

### Langkah 4 - Versi, Secrets, dan Keamanan

**Versi saat ini:** `version: 1.0.0+1` pada `pubspec.yaml`. Versi ini **tidak
diubah** dan tidak dibuat tag.

**Usulan versi berikutnya:** `1.0.1+2`, lalu rencana tag `v1.0.1` pada commit
yang sudah lolos CI.

- `1.0.0 -> 1.0.1` adalah **patch** karena perubahan hanya pada otomatisasi
  CI/CD, perbaikan konfigurasi build (heap Gradle), dan penyesuaian import test;
  tidak ada fitur baru yang terlihat pengguna dan tidak ada breaking change.
- `+1 -> +2` menaikkan **build number** agar setiap unggahan ke Play Console
  memiliki `versionCode` yang lebih besar. Build number harus selalu naik dan
  tidak boleh diulang.
- Tag `v1.0.1` baru dibuat **setelah** commit tersebut lolos workflow. Pada
  jobsheet ini tag tidak dibuat.

**Hasil audit repository (jujur):**

| Pemeriksaan | Hasil |
|---|---|
| File `*.jks`, `*.keystore`, `key.properties`, `.env` yang ter-track | **Tidak ada** |
| Pola `--dart-define` sensitif | Tidak ada nilai rahasia. Yang ada hanya `PERF_LABEL`/`PERF_AUTORUN` di Week 11 (bukan credential) |
| `google-services.json` ter-track | **Ada** di `week6_authentication_security_fcm`, `week7_clean_architecture`, dan `week11_performance-optimization` (warisan minggu sebelumnya) |
| `.gitignore` | `android/.gitignore` sudah mengabaikan `key.properties`, `*.keystore`, `*.jks`. Ditambahkan pengaman `.env`, `*.p12`, `*.pem` di `.gitignore` project dan root repository |
| Keystore/password/token di workflow | Tidak ada |

Catatan: `google-services.json` berisi konfigurasi klien Firebase (termasuk API
key klien), **bukan** server secret, tetapi tetap perlu ditinjau pembatasan API
key-nya. File tersebut tidak dihapus karena dibutuhkan project minggu lama.

**Prinsip keamanan yang diterapkan/didokumentasikan:**

1. Secret produksi harus lewat **GitHub Actions Secrets**, bukan hardcode.
2. Secret tidak boleh dicetak ke log. Workflow ini tidak mencetak secret apa pun.
3. URL API atau nama environment bukan credential; credential adalah token/key.
4. Nilai `--dart-define` dapat diekstrak dari aplikasi klien, jadi jangan dipakai
   untuk menyimpan secret.
5. Keystore produksi tidak boleh berada di repository dan tidak boleh dipakai
   pada workflow `pull_request`, terutama PR dari fork.

![Audit file sensitif dan .gitignore](screenshots/11-secret-audit.png)

### Langkah 5 - Menjalankan dan Mengevaluasi Pipeline

Bagian ini **belum berisi hasil run** karena push belum dilakukan. Placeholder
lengkap ada di bagian 6.

**Urutan yang harus dilakukan setelah review:**

1. Review perubahan dan pastikan `git status` bersih.
2. Jalankan `git push origin main` (hanya pemilik repository).
3. Buka tab **Actions** repository, pilih run **Flutter CI** untuk commit terbaru.
4. Tinjau setiap step: Checkout, Set up Flutter, Get dependencies, Check
   formatting, Analyze, Test with coverage, Build release APK, Build release AAB,
   Upload Android builds.
5. Unduh artefak `android-builds` dan periksa isinya (APK + AAB).
6. Catat URL run dan SHA commit pemicu.
7. Ambil screenshot tab Actions, daftar step, dan bagian Artifacts.

**Skenario verifikasi kegagalan (opsional, tidak dijalankan otomatis):** untuk
membuktikan test gagal membuat job gagal tanpa mengacaukan `main`, lakukan di
fork atau branch sementara: ubah satu ekspektasi test menjadi salah (misalnya
`expect(result, isFalse)` pada kasus yang seharusnya `true`), buka PR ke `main`,
amati job **Test with coverage** gagal dan step build/upload tidak berjalan,
lalu tutup PR tanpa merge. Jangan melakukan perubahan ini langsung di `main`.

### Langkah 6 - Tugas

- [x] Workflow CI berisi format, analyze, dan test.
- [x] APK dan AAB dibangun lalu disimpan sebagai artefak `android-builds`.
- [x] Slot bukti run dan commit disediakan (bagian 6).
- [x] README mendokumentasikan versi berikutnya, pemeriksaan yang dijalankan, dan
      risiko keamanan yang masih perlu ditangani.

## 5. Tabel Pemeriksaan Pipeline

| Pemeriksaan | Perintah | Tujuan | Hasil Lokal |
|---|---|---|---|
| Dependency | `flutter pub get` | Memastikan dependency dapat diunduh dan `pubspec.lock` konsisten | Lulus |
| Format | `dart format --output=none --set-exit-if-changed .` | Menjaga gaya kode seragam; gagal jika ada file yang perlu diformat | Lulus, 0 file berubah |
| Analyze | `flutter analyze --fatal-infos` | Menangkap error, warning, dan info analyzer | Lulus, `No issues found!` |
| Test | `flutter test --coverage` | Memastikan perilaku aplikasi sesuai test dan menghasilkan data coverage | Lulus, 19 test |
| Build APK | `flutter build apk --release` | Menghasilkan paket instalasi untuk uji internal | Lulus, 45,72 MB |
| Build AAB | `flutter build appbundle --release` | Menghasilkan paket distribusi Google Play | Lulus setelah perbaikan heap, 45,24 MB |
| Upload artifact | `actions/upload-artifact@v4` | Menyimpan APK dan AAB agar dapat diunduh dari run | Baru diuji di GitHub setelah push |

Ringkasan coverage lokal: 74 baris ditemukan, 74 baris teruji (100%) pada file
`is_valid_task_title.dart`, `task_list_page.dart`, dan `task_service.dart`.
Angka ini **bukan** coverage seluruh aplikasi karena `main.dart` dan beberapa
file lain tidak dihitung oleh test saat ini.
Bukti: [`15-coverage-summary-output.txt`](screenshots/15-coverage-summary-output.txt).

![Pemeriksaan akhir format, analyze, test](screenshots/12-final-checks.png)

## 6. Bukti Eksekusi Workflow

> **DIISI SETELAH PUSH.** Semua nilai di bawah masih placeholder karena
> repository belum di-push dan workflow belum pernah berjalan di GitHub.

### 6.1 Identitas Run

| Item | Nilai |
|---|---|
| URL run GitHub Actions | `DIISI SETELAH PUSH: https://github.com/<owner>/<repo>/actions/runs/<run-id>` |
| SHA commit pemicu | `DIISI SETELAH PUSH: <sha-commit-yang-dipush>` |
| Branch | `main` |
| Event | `push` |
| Status keseluruhan | `DIISI SETELAH PUSH: success / failure` |
| Waktu mulai dan durasi | `DIISI SETELAH PUSH` |
| Artefak | `android-builds` (retensi 7 hari) |

### 6.2 Status Tiap Step

| Step | Status | Catatan |
|---|---|---|
| Checkout | `DIISI SETELAH PUSH` | |
| Set up Flutter | `DIISI SETELAH PUSH` | |
| Get dependencies | `DIISI SETELAH PUSH` | |
| Check formatting | `DIISI SETELAH PUSH` | |
| Analyze | `DIISI SETELAH PUSH` | |
| Test with coverage | `DIISI SETELAH PUSH` | |
| Build release APK | `DIISI SETELAH PUSH` | |
| Build release AAB | `DIISI SETELAH PUSH` | |
| Upload Android builds | `DIISI SETELAH PUSH` | |

### 6.3 Screenshot Setelah Push (placeholder)

![Daftar run Flutter CI di tab Actions](screenshots/13-github-actions-list.png)

![Daftar step run Flutter CI](screenshots/14-github-actions-steps.png)

![Artefak android-builds pada halaman run](screenshots/15-github-artifacts.png)

### 6.4 Daftar Screenshot yang Perlu Diambil Manual

File `.png` belum dibuat (tidak boleh dipalsukan). Ambil screenshot dari layar
berikut dan simpan dengan nama yang sama seperti pada README.

| File | Yang harus dibuka | Bagian layar yang harus terlihat |
|---|---|---|
| `01-environment.png` | Terminal, jalankan `flutter --version`, `git branch --show-current`, `git rev-parse --show-toplevel` | Versi Flutter/Dart, branch `main`, path root repository |
| `02-workflow-file.png` | `.github/workflows/flutter-ci.yml` di editor | `name`, `on`, `permissions`, `concurrency`, `working-directory`, daftar step |
| `03-pub-get-format.png` | Output `flutter pub get` dan `dart format --output=none --set-exit-if-changed .` | `Got dependencies!` dan `0 changed`, exit 0 |
| `04-analyze-before-fix.png` | `screenshots/03-analyze-before-fix-output.txt` | `37 issues found` dan pesan `uri_does_not_exist` |
| `05-analyze-after-fix.png` | `screenshots/04-analyze-after-fix-output.txt` | `No issues found!` |
| `06-test-coverage.png` | `screenshots/14-final-test-output.txt` | `All tests passed!` dengan `+19` |
| `07-build-apk.png` | `screenshots/07-build-apk-output.txt` | `Built ... app-release.apk (45.7MB)` |
| `08-build-appbundle-failed.png` | `screenshots/08-build-appbundle-failed-output.txt` | `Gradle build daemon disappeared unexpectedly`, `JVM crash log`, `FAILURE` |
| `09-build-appbundle-fixed.png` | `screenshots/09-build-appbundle-after-fix-output.txt` | `Built ... app-release.aab (45.2MB)` |
| `10-artifacts-local.png` | `screenshots/10-artifact-info-output.txt` | Path, ukuran byte/MB, dan SHA-256 APK/AAB |
| `11-secret-audit.png` | `screenshots/11-secret-audit-output.txt` | Hasil audit file sensitif, daftar `google-services.json`, pola `.gitignore` |
| `12-final-checks.png` | Output format, analyze, dan test final | `0 changed`, `No issues found!`, `All tests passed!` |
| `13-github-actions-list.png` | Tab **Actions** setelah push | Run **Flutter CI** untuk commit terbaru, status hijau |
| `14-github-actions-steps.png` | Detail run setelah push | Semua step dari Checkout sampai Upload Android builds berstatus hijau |
| `15-github-artifacts.png` | Bagian **Artifacts** pada halaman run | Artefak `android-builds` dan tombol unduh |

### 6.5 Catatan Commit yang Menghasilkan Artefak

`DIISI SETELAH PUSH`: tulis SHA commit, judul commit, tautan run, dan nama
artefak yang diunduh. Artefak dari workflow ini hanya berlaku untuk commit
tersebut, bukan untuk seluruh riwayat repository.

## 7. Versi Berikutnya dan Risiko Keamanan yang Belum Ditangani

### 7.1 Rencana Versi

| Item | Nilai |
|---|---|
| Versi saat ini | `1.0.0+1` |
| Usulan versi berikutnya | `1.0.1+2` |
| Jenis kenaikan | Patch + build number |
| Alasan | Perubahan internal (CI/CD, heap Gradle, import test), tanpa fitur atau breaking change |
| Rencana tag | `v1.0.1` pada commit yang sudah lolos CI (belum dibuat) |

### 7.2 Risiko yang Masih Perlu Ditangani

1. **Signing release belum dikonfigurasi.** Build release memakai debug signing.
   Sebelum publikasi, buat keystore produksi, simpan di luar repository, dan
   konfigurasikan lewat secrets/variabel yang aman.
2. **Keystore dan password belum ada di CI.** Ini disengaja. Jika nanti
   diperlukan signing otomatis, gunakan GitHub Actions Secrets dan jangan pernah
   mencetaknya ke log.
3. **Action belum di-pin ke commit SHA.** `actions/checkout@v4`,
   `subosito/flutter-action@v2`, dan `actions/upload-artifact@v4` memakai tag.
   Untuk rantai pasok yang lebih ketat, pin ke SHA commit dan tinjau
   pembaruannya.
4. **Retensi artefak hanya 7 hari.** Jika artefak perlu disimpan lebih lama,
   unggah ke storage rilis terpisah dengan kontrol akses.
5. **`google-services.json` ter-track di minggu lama.** Bukan server secret,
   tetapi API key klien perlu dibatasi (API restrictions) dan ditinjau ulang.
6. **`--dart-define` bukan tempat menyimpan secret.** Nilainya dapat diekstrak
   dari aplikasi klien.
7. **PR dari fork tidak mendapat secrets.** Jangan menambahkan step yang
   membutuhkan signing/secret ke workflow `pull_request`.
8. **Belum ada uji perangkat nyata dan uji Play Console.** Build sukses bukan
   jaminan aplikasi siap publikasi.
9. **Versi Flutter mengikuti channel `stable`.** Runner dapat memakai rilis
   Flutter yang lebih baru dari lokal (3.47.2). Jika muncul perbedaan
   format/analyzer, pin versi Flutter di workflow.

## 8. Kendala dan Temuan

| Temuan | Detail | Tindakan |
|---|---|---|
| Import package Week 12 terbawa | 37 issue analyzer karena test mengimpor `week12_pengujian_dan_jaminan_kualitas` | Import diganti ke `week13_ci_cd_dan_otomatisasi`; analyze bersih |
| Build AAB gagal (Gradle daemon berhenti) | Gradle daemon mati saat memakai `-Xmx8G` pada RAM 7,7 GB; log memuat `JVM crash log` | Heap diturunkan ke `-Xmx3G`, metaspace `1G`; build berhasil |
| Android license `unknown` | `flutter doctor` melaporkan license belum dikonfirmasi | Build lokal tetap berhasil; jika CI/emulator gagal, terima license SDK |
| GitHub Actions belum dijalankan | Belum ada push (sesuai aturan) | Bukti run disiapkan sebagai placeholder yang jelas |
| Warning PowerShell | Stream stderr Gradle dibungkus sebagai `NativeCommandError` | Kosmetik; exit code tetap 0 dan artefak dihasilkan |

Tidak ada pemeriksaan yang dihapus atau dilonggarkan. Tidak ada secret/keystore
yang ditambahkan ke repository.

## 9. Jawaban Refleksi

### 9.1 Masalah apa yang ditemukan otomatis sebelum perubahan di-merge?

Pada pemeriksaan lokal, analyzer menemukan **37 issue** yang membuat
`flutter analyze --fatal-infos` gagal: import package Week 12 tidak ada di
project Week 13, sehingga fungsi dan kelas tidak dikenali. Ini ditemukan sebelum
merge dan diperbaiki di akar masalahnya (nama package pada import test), bukan
dengan mematikan aturan analyzer. Format sudah bersih, dan 19 test lulus.

Di luar pemeriksaan statis, build AAB juga menemukan masalah nyata berupa Gradle
daemon yang berhenti saat konfigurasi heap `-Xmx8G` dipakai pada mesin dengan
RAM terbatas. Ini menunjukkan bahwa pemeriksaan CI perlu mencakup build, bukan
hanya test.

Bagian hasil run GitHub (apakah step CI menemukan masalah tambahan di runner)
**dilengkapi setelah push** pada bagian 6.

### 9.2 Informasi apa yang dibutuhkan untuk menyelidiki build yang gagal?

- URL run dan nama workflow/job/step yang gagal.
- SHA commit dan branch yang memicu.
- Log lengkap step yang gagal, dengan secret disamarkan.
- Perintah persis yang dijalankan dan exit code-nya.
- Versi runner, Flutter, Dart, Java, Gradle, dan Android SDK.
- Isi `pubspec.lock` dan status cache dependency.
- Daftar artefak yang berhasil/gagal diunggah.
- Apakah kegagalan bisa direproduksi lokal dengan perintah yang sama.
- Untuk kegagalan build Android: konfigurasi signing, heap Gradle, dan izin SDK.

### 9.3 Bagian mana yang masih perlu persetujuan atau pemeriksaan manual sebelum rilis?

1. Konfigurasi signing release dan penyimpanan keystore yang aman.
2. Kenaikan versi dan build number (`1.0.1+2`) serta tag `v1.0.1`.
3. Peninjauan izin Android, metadata aplikasi, dan kebijakan privasi.
4. Uji instalasi APK dan uji alur utama di perangkat nyata.
5. Peninjauan artefak yang dihasilkan CI dan catatan commit pemicu.
6. Pemeriksaan pembatasan API key (termasuk `google-services.json` lama).
7. Persetujuan manual sebelum unggah ke Play Console; workflow ini tidak
   melakukan deployment otomatis.

## 10. Kesimpulan

Workflow **Flutter CI** berhasil dibuat di root repository dan diarahkan ke
project Flutter di subfolder melalui `working-directory` serta path artefak yang
disesuaikan. Pemeriksaan format, analyze, dan test berjalan lokal dengan hasil
bersih setelah memperbaiki import package yang salah. APK dan AAB release
berhasil dibangun lokal setelah memperbaiki konfigurasi heap Gradle, lalu
disiapkan untuk diunggah sebagai artefak `android-builds` selama 7 hari.

Tidak ada secret atau keystore yang ditambahkan. Permission workflow dibatasi
`contents: read`, dan workflow tidak bergantung pada secret sehingga aman untuk
PR dari fork. Bukti eksekusi GitHub Actions masih berupa placeholder karena push
belum dilakukan; bagian tersebut harus dilengkapi setelah pemilik repository
melakukan push dan menjalankan workflow.

# Jobsheet #12 - Pengujian dan Jaminan Kualitas

| | |
|---|---|
| Nama | Bagas Ardiansa Putra |
| NIM | 244107020166 |
| Kelas | TI-3D |
| Mata kuliah | Pemrograman Mobile |
| Flutter | 3.47.2 (stable) / Dart 3.13.2 |
| Nama package | `week12_pengujian_dan_jaminan_kualitas` |

## 1. Tujuan

1. Menulis pengujian berdasarkan perilaku, bukan sekadar mengejar angka cakupan.
2. Menerapkan pola Arrange-Act-Assert (AAA) dan kasus tepi pada pengujian unit.
3. Menguji kode asinkron serta dependensi memakai repository palsu (fake).
4. Menguji widget untuk keadaan awal, validasi, aksi berhasil, loading, dan error.
5. Menulis satu pengujian integrasi untuk alur utama.
6. Melakukan uji regresi untuk bug validasi judul.
7. Meninjau cakupan pengujian dan memahami keterbatasannya.

## 2. Struktur Folder dan File

```text
week12_ Pengujian dan Jaminan Kualitas/
├── lib/
│   ├── is_valid_task_title.dart          # validasi judul (fungsi murni)
│   ├── task_repository.dart              # abstract interface repository
│   ├── task_service.dart                 # service yang menerima repository
│   ├── in_memory_task_repository.dart    # implementasi repository untuk aplikasi
│   ├── task_list_page.dart               # halaman "Daftar tugas"
│   └── main.dart                         # entry point aplikasi
├── test/
│   ├── is_valid_task_title_test.dart     # unit test + AAA + kasus tepi
│   ├── task_service_test.dart            # unit test dependensi (fake)
│   ├── task_list_page_test.dart          # widget test
│   ├── regression_whitespace_title_test.dart
│   └── support/
│       └── fake_task_repository.dart     # fake repository
├── integration_test/
│   └── app_test.dart                     # pengujian integrasi alur tambah tugas
├── screenshots/                          # output teks + placeholder screenshot
├── pubspec.yaml
└── README.md
```

Kode Dart diletakkan di struktur standar Flutter agar `flutter test` menemukannya.
Folder laporan ini sekaligus menjadi root project Flutter untuk Week 12.

## 3. Langkah Pengerjaan

### Langkah 1 - Pengujian berdasarkan perilaku

Validator dibuat sebagai fungsi murni agar mudah diuji tanpa widget:

```dart
bool isValidTaskTitle(String value) {
  return value.trim().isNotEmpty;
}
```

Pengujian perilaku pertama:

```dart
group('isValidTaskTitle', () {
  test('menerima judul berisi teks', () {
    expect(isValidTaskTitle('Belajar Flutter'), isTrue);
  });

  test('menolak teks kosong atau hanya spasi', () {
    expect(isValidTaskTitle(''), isFalse);
    expect(isValidTaskTitle('   '), isFalse);
  });
});
```

Perintah dan hasil:

```bash
flutter test test/is_valid_task_title_test.dart
# 00:00 +2: All tests passed!
```

Output lengkap: [`screenshots/01-output.txt`](screenshots/01-output.txt)

![Unit test langkah 1 lulus](screenshots/01-unit-test-lulus.png)

### Langkah 2 - Pola Arrange, Act, Assert dan kasus tepi

Test dirapikan dengan komentar `// Arrange`, `// Act`, `// Assert`. Kasus tepi yang
ditambahkan:

| Kasus tepi | Input | Harapan |
|---|---|---|
| String kosong | `''` | ditolak |
| Spasi saja | `'     '` | ditolak |
| Tab/newline saja | `'\t\n\t\n'` | ditolak |
| Spasi di awal/akhir, ada teks | `'   Kerjakan laporan   '` | diterima |
| Satu karakter (batas) | `'A'` | diterima |
| Teks panjang | `'Tugas panjang ' * 200` | diterima |

Contoh potongan:

```dart
test('menolak string yang hanya berisi tab dan newline', () {
  // Arrange
  const title = '\t\n\t\n';

  // Act
  final result = isValidTaskTitle(title);

  // Assert
  expect(result, isFalse);
});
```

```bash
flutter test test/is_valid_task_title_test.dart
# 00:00 +7: All tests passed!
```

Output lengkap: [`screenshots/02-output.txt`](screenshots/02-output.txt)

![AAA dan kasus tepi](screenshots/02-aaa-edge-case.png)

### Langkah 3 - Menguji kode asinkron dan dependensi

Kontrak repository dan service:

```dart
abstract interface class TaskRepository {
  Future<List<String>> getTasks();
}

class TaskService {
  TaskService(this._repository);

  final TaskRepository _repository;

  Future<List<String>> loadTasks() {
    return _repository.getTasks();
  }
}
```

Fake repository dapat mengembalikan data atau melempar error:

```dart
class FakeTaskRepository implements TaskRepository {
  FakeTaskRepository({this.tasks = const [], this.error});

  final List<String> tasks;
  final Exception? error;
  int callCount = 0;

  @override
  Future<List<String>> getTasks() async {
    callCount++;
    if (error != null) {
      throw error!;
    }
    return List<String>.of(tasks);
  }
}
```

Pengujian memastikan error **diteruskan**, bukan diubah diam-diam menjadi daftar
kosong:

```dart
await expectLater(
  service.loadTasks(),
  throwsA(isA<Exception>()),
);
```

```bash
flutter test test/task_service_test.dart
# 00:00 +3: All tests passed!
```

Output lengkap: [`screenshots/03-output.txt`](screenshots/03-output.txt)

![Pengujian dependensi asinkron](screenshots/03-async-dependency.png)

### Langkah 4 - Pengujian widget

Halaman `TaskListPage` menerima `TaskService` lewat konstruktor agar dapat diuji
dengan fake. Kontrol penting memiliki `Key`:

- `Key('task-title-field')` untuk input judul.
- `Key('save-task-button')` untuk tombol simpan.
- `Key('task-title-error')`, `Key('task-empty-state')`,
  `Key('task-loading-indicator')`, dan `Key('task-error-message')` untuk keadaan UI.

Potongan widget test aksi berhasil:

```dart
await tester.pumpWidget(_buildApp(FakeTaskRepository()));
await tester.pumpAndSettle();

await tester.enterText(
  find.byKey(const Key('task-title-field')),
  'Belajar Flutter',
);
await tester.tap(find.byKey(const Key('save-task-button')));
await tester.pumpAndSettle();

expect(find.text('Belajar Flutter'), findsOneWidget);
expect(find.byType(ListTile), findsOneWidget);
```

Widget test yang dibuat:

1. Judul halaman dan keadaan data kosong.
2. Judul kosong menampilkan pesan error dan tidak menambah item.
3. Input valid menambahkan tugas ke daftar.
4. Data awal dari repository tampil.
5. Indikator loading saat data dimuat (memakai `Completer`, bukan `Future.delayed`).
6. Pesan error ketika repository gagal.
7. Tombol "Coba lagi" memuat ulang setelah error.
8. Aksi selesai pada keyboard menyimpan tugas.

```bash
flutter test test/task_list_page_test.dart
# 00:07 +8: All tests passed!
flutter analyze
# No issues found!
```

Output lengkap: [`screenshots/04-output.txt`](screenshots/04-output.txt),
[`screenshots/05-analyze-step4-output.txt`](screenshots/05-analyze-step4-output.txt),
[`screenshots/17-widget-test-final-output.txt`](screenshots/17-widget-test-final-output.txt)

![Pengujian widget](screenshots/04-widget-test.png)

Tampilan aplikasi yang diuji:

![Aplikasi daftar tugas](screenshots/13-app-berjalan.png)

### Langkah 5 - Pengujian integrasi dan regresi

Dependensi ditambahkan ke `pubspec.yaml`:

```yaml
dev_dependencies:
  flutter_test:
    sdk: flutter
  integration_test:
    sdk: flutter
```

```bash
flutter pub get
# Got dependencies!
```

![flutter pub get](screenshots/05-pub-get.png)

Pengujian integrasi `integration_test/app_test.dart` menjalankan aplikasi
sesungguhnya melalui `app.main()`:

```dart
IntegrationTestWidgetsFlutterBinding.ensureInitialized();

testWidgets('pengguna dapat menambahkan tugas', (tester) async {
  app.main();
  await tester.pumpAndSettle();

  await tester.enterText(
    find.byKey(const Key('task-title-field')),
    'Tugas integrasi',
  );
  await tester.tap(find.byKey(const Key('save-task-button')));
  await tester.pumpAndSettle();

  expect(find.text('Tugas integrasi'), findsOneWidget);
});
```

Pemeriksaan perangkat:

```bash
flutter devices
# Windows (desktop), Chrome (web), Edge (web)
flutter emulators
# No emulators available.
```

Perintah yang dicoba dan hasil aslinya:

```bash
flutter test integration_test/app_test.dart -d chrome
# Web devices are not supported for integration tests yet.

flutter test integration_test/app_test.dart -d windows
# No Windows desktop project configured. ...
```

Jadi pengujian integrasi **belum dapat dijalankan** di lingkungan ini. Tidak ada
hasil yang dipalsukan. Output lengkap:
[`screenshots/06-pub-get-output.txt`](screenshots/06-pub-get-output.txt),
[`screenshots/07-devices-output.txt`](screenshots/07-devices-output.txt),
[`screenshots/08-integration-chrome-output.txt`](screenshots/08-integration-chrome-output.txt),
[`screenshots/09-integration-windows-output.txt`](screenshots/09-integration-windows-output.txt),
[`screenshots/10-emulators-output.txt`](screenshots/10-emulators-output.txt)

![Daftar perangkat](screenshots/06-devices.png)

![Integration test gagal karena perangkat](screenshots/07-integration-gagal.png)

#### Uji regresi: judul hanya spasi

Bug potensial: jika validasi memakai `rawTitle.isEmpty` (bukan
`isValidTaskTitle`), judul berisi spasi akan lolos. Saya sengaja mengembalikan
implementasi ke versi naif tersebut, menjalankan test regresi, lalu memperbaikinya.

Bukti sebelum perbaikan (test merah):

```text
Expected: exactly one matching candidate
  Actual: _KeyWidgetFinder:<Found 0 widgets with key [<'task-title-error'>]: []>
00:03 +0 -1: Some tests failed.
```

Bukti sesudah perbaikan (test hijau):

```text
00:00 +0: judul hanya spasi ditolak dan tidak masuk daftar
00:01 +1: All tests passed!
```

Perbaikan yang dipakai:

```dart
if (!isValidTaskTitle(rawTitle)) {
  setState(() {
    _validationError = 'Judul tugas tidak boleh kosong';
  });
  return;
}
```

Output lengkap:
[`screenshots/11-regression-before-output.txt`](screenshots/11-regression-before-output.txt),
[`screenshots/12-regression-after-output.txt`](screenshots/12-regression-after-output.txt)

![Regresi sebelum perbaikan](screenshots/08-regression-before.png)

![Regresi sesudah perbaikan](screenshots/09-regression-after.png)

Seluruh suite setelah perbaikan:

```bash
flutter test
# 00:04 +17: All tests passed!
```

### Langkah 6 - Praktikum test suite fitur tugas

Skenario perilaku yang didokumentasikan (tiga minimal, termasuk kasus tepi dan
kegagalan):

| No | Skenario | Jenis | Input | Hasil yang diharapkan | Status |
|---:|---|---|---|---|---|
| 1 | Judul berisi teks diterima | Unit | `'Belajar Flutter'` | `true` | Lulus |
| 2 | Judul kosong ditolak | Unit | `''` | `false` | Lulus |
| 3 | Spasi/tab/newline saja ditolak | Unit (kasus tepi) | `'\t\n\t\n'` | `false` | Lulus |
| 4 | Spasi awal/akhir dengan teks diterima | Unit (kasus tepi) | `'  Laporan  '` | `true` | Lulus |
| 5 | Satu karakter diterima | Unit (batas) | `'A'` | `true` | Lulus |
| 6 | Teks panjang diterima | Unit (batas) | 2.800 karakter | `true` | Lulus |
| 7 | Service meneruskan data | Unit dependensi | `['Belajar', 'Mengerjakan']` | daftar sama | Lulus |
| 8 | Repository kosong | Unit dependensi | `[]` | daftar kosong | Lulus |
| 9 | Error repository diteruskan | Unit dependensi (kegagalan) | `Exception` | `throwsA` | Lulus |
| 10 | Tampilan awal + data kosong | Widget | repository kosong | judul, key, empty state | Lulus |
| 11 | Input tidak valid | Widget | `''` lalu tap | pesan error, item tidak bertambah | Lulus |
| 12 | Input valid | Widget | `'Belajar Flutter'` | teks muncul, field kosong | Lulus |
| 13 | Data awal repository | Widget | `['Tugas A', 'Tugas B']` | 2 `ListTile` | Lulus |
| 14 | Indikator loading | Widget | `Completer` tertunda | spinner muncul lalu hilang | Lulus |
| 15 | Pesan error | Widget | repository melempar error | teks "Gagal memuat tugas" | Lulus |
| 16 | Tombol coba lagi | Widget | gagal sekali lalu sukses | data tampil, 2 panggilan | Lulus |
| 17 | Simpan lewat keyboard | Widget | teks + aksi `done` | item masuk daftar | Lulus |
| 18 | Regresi judul spasi | Widget regresi | `'    '` | error, tidak masuk daftar | Lulus setelah perbaikan |
| 19 | Alur tambah tugas | Integrasi | `'Tugas integrasi'` | teks muncul | Belum dijalankan (tanpa perangkat) |

Pengujian unit memakai `group`, pengujian dependensi memakai
`FakeTaskRepository` untuk sukses dan error, dan pengujian UI mencakup tampilan
awal, input tidak valid, serta aksi pengguna berhasil.

Perintah verifikasi:

```bash
flutter test
# 00:03 +17: All tests passed!

flutter analyze
# No issues found! (ran in 7.1s)

flutter test integration_test/app_test.dart -d chrome
# Web devices are not supported for integration tests yet.
```

Tidak ada kegagalan test yang disebabkan urutan test, data bersama, atau
ketergantungan jaringan. Setiap test membuat repository/fake sendiri, tidak ada
state global, dan tidak ada akses jaringan.

Output lengkap:
[`screenshots/14-flutter-test-step6-output.txt`](screenshots/14-flutter-test-step6-output.txt),
[`screenshots/15-analyze-step6-output.txt`](screenshots/15-analyze-step6-output.txt)

![Seluruh test lulus](screenshots/10-flutter-test.png)

![Flutter analyze bersih](screenshots/11-analyze.png)

### Langkah 7 - Cakupan pengujian

```bash
flutter test --coverage
# 00:09 +19: All tests passed!
```

Cakupan awal sebelum dua test tambahan adalah **94,59%** (70/74 baris). Baris
yang belum teruji adalah cabang tombol "Coba lagi" dan aksi keyboard. Setelah
kedua test ditambahkan, hasil akhir:

```text
Per-file coverage:
lib\is_valid_task_title.dart : 2/2 (100.0%)
lib\task_service.dart : 3/3 (100.0%)
lib\task_list_page.dart : 69/69 (100.0%)

TOTAL: 74/74 (100.00%)
```

Angka ini **hanya petunjuk**, bukan jaminan semua perilaku diperiksa. `lcov`
hanya menghitung file yang dimuat oleh test. `lib/main.dart` dan
`lib/in_memory_task_repository.dart` tidak ikut terukur karena tidak diimpor
langsung oleh test unit/widget. `genhtml`/`lcov` tidak tersedia di mesin ini,
sehingga laporan HTML tidak dibuat; persentase dihitung langsung dari
`coverage/lcov.info`.

Output lengkap:
[`screenshots/16-coverage-run-output.txt`](screenshots/16-coverage-run-output.txt),
[`screenshots/18-coverage-final-output.txt`](screenshots/18-coverage-final-output.txt),
[`screenshots/19-coverage-summary.txt`](screenshots/19-coverage-summary.txt)

![Cakupan pengujian](screenshots/12-coverage.png)

## 4. Tabel Skenario Pengujian

Lihat tabel 19 skenario pada Langkah 6 di atas. Ringkasannya: 6 skenario unit
validasi, 3 skenario unit dependensi, 8 skenario widget, 1 skenario regresi, dan
1 skenario integrasi. Seluruh test unit/widget lulus; test integrasi tertunda
karena tidak ada perangkat yang kompatibel.

## 5. Hasil Perintah

| Perintah | Hasil |
|---|---|
| `flutter test test/is_valid_task_title_test.dart` (Langkah 1) | 2 test lulus |
| `flutter test test/is_valid_task_title_test.dart` (Langkah 2) | 7 test lulus |
| `flutter test test/task_service_test.dart` | 3 test lulus |
| `flutter test test/task_list_page_test.dart` | 8 test lulus |
| `flutter test test/regression_whitespace_title_test.dart` | gagal sebelum perbaikan, lulus sesudahnya |
| `flutter test` (Langkah 6) | 17 test lulus |
| `flutter test --coverage` (akhir) | 19 test lulus |
| `flutter analyze` | No issues found! |
| `flutter test integration_test/app_test.dart -d chrome` | gagal: web belum mendukung integration test |
| `flutter test integration_test/app_test.dart -d windows` | gagal: project Windows belum dikonfigurasi |
| `flutter test --coverage` | 74/74 baris terukur (100%) |

## 6. Kendala dan Temuan yang Belum Terselesaikan

1. **Integration test belum dijalankan.** Tidak ada emulator/perangkat Android
   (`flutter emulators` → `No emulators available.`), Chrome/Edge belum didukung
   untuk integration test, dan target Windows belum dikonfigurasi serta Visual
   Studio tidak terpasang. File test sudah ada dan siap dijalankan saat perangkat
   tersedia.
2. **Cakupan tidak mengukur seluruh aplikasi.** `main.dart` dan
   `in_memory_task_repository.dart` tidak dimuat oleh test unit/widget, sehingga
   tidak muncul di `lcov`. Integration test akan menutup celah ini jika sudah
   dapat dijalankan.
3. **Tugas hanya disimpan di state halaman.** Sesuai kontrak jobsheet,
   `TaskRepository` hanya memiliki `getTasks()`. Tugas yang ditambahkan belum
   dipersistenkan ke repository, jadi akan hilang saat halaman dimuat ulang.
4. **Laporan HTML cakupan tidak dibuat** karena `lcov`/`genhtml` tidak tersedia.

## 7. Jawaban Refleksi

### 7.1 Bug apa yang paling mungkin terlewat tanpa pengujian yang Anda tulis?

Bug validasi judul yang hanya berisi spasi. Jika validasi memakai
`rawTitle.isEmpty`, string `'    '` dianggap valid dan masuk ke daftar. Unit test
`isValidTaskTitle('   ')` dan widget test regresi menangkap bug ini; bukti test
merah sebelum perbaikan ada di `screenshots/11-regression-before-output.txt`.
Bug lain yang mudah terlewat adalah error repository yang diam-diam diubah
menjadi daftar kosong. Test `expectLater(service.loadTasks(), throwsA(...))`
memastikan kegagalan tidak tersamarkan sebagai "Belum ada tugas".

### 7.2 Bagian mana yang perlu fake, dan bagaimana fake itu membuat pengujian lebih konsisten?

Bagian yang perlu fake adalah `TaskRepository`, karena kontraknya asinkron dan
pada aplikasi nyata dapat terhubung ke penyimpanan/jaringan. `FakeTaskRepository`
memberi data sukses, daftar kosong, atau error secara deterministik tanpa
jaringan dan tanpa `Future.delayed`. `_PendingTaskRepository` memakai `Completer`
agar keadaan loading dapat diperiksa tepat saat spinner tampil.
`_FailOnceTaskRepository` mensimulasikan kegagalan sementara untuk menguji tombol
"Coba lagi". Dengan fake, hasil test tidak bergantung pada waktu, data bersama,
atau kondisi server, sehingga kegagalan test benar-benar menunjukkan masalah
logika.

### 7.3 Apa perbedaan nilai yang diberikan pengujian widget dan pengujian integrasi pada fitur Anda?

Widget test memberi kontrol rinci dan cepat atas setiap keadaan halaman: data
kosong, loading, error, input tidak valid, input valid, retry, dan aksi keyboard.
Widget test memakai fake sehingga dapat memaksa kondisi yang sulit dibuat di
aplikasi nyata. Namun widget test tidak membuktikan bahwa `main()` benar-benar
merakit aplikasi, tema, dan repository dengan benar. Pengujian integrasi
menjalankan `app.main()` di perangkat dan memeriksa alur pengguna sesungguhnya
dari input sampai item tampil. Nilainya adalah keyakinan end-to-end, tetapi
biayanya lebih lambat dan bergantung pada perangkat; pada lingkungan ini
integrasi belum dapat dijalankan.

## 8. Kesimpulan

Jobsheet #12 telah dikerjakan sampai tahap pengujian unit, dependensi, widget,
regresi, dan peninjauan cakupan. Seluruh **19 test** unit/widget lulus dan
`flutter analyze` bersih. Uji regresi membuktikan bug judul spasi gagal sebelum
perbaikan dan lulus sesudahnya. Cakupan `lcov` mencapai 100% dari file yang
terukur, dengan catatan bahwa `main.dart` dan repository in-memory belum terukur.
Pengujian integrasi sudah ditulis tetapi belum dapat dijalankan karena tidak ada
perangkat/emulator yang kompatibel; kendala ini dicatat apa adanya, bukan
dipalsukan.

## 9. Screenshot yang Perlu Diambil Manual

Jalankan perintah berikut dari folder `week12_ Pengujian dan Jaminan Kualitas`,
lalu simpan tangkapan layar terminal/aplikasi dengan nama yang tertera.

| Nama file | Perintah | Bagian yang harus terlihat |
|---|---|---|
| `screenshots/01-unit-test-lulus.png` | `flutter test test/is_valid_task_title_test.dart` | dua nama test dan `All tests passed!` |
| `screenshots/02-aaa-edge-case.png` | `flutter test test/is_valid_task_title_test.dart` | tujuh test dan `All tests passed!` |
| `screenshots/03-async-dependency.png` | `flutter test test/task_service_test.dart` | tiga test dan `All tests passed!` |
| `screenshots/04-widget-test.png` | `flutter test test/task_list_page_test.dart` | delapan test widget dan `All tests passed!` |
| `screenshots/05-pub-get.png` | `flutter pub get` | `Got dependencies!` |
| `screenshots/06-devices.png` | `flutter devices` | daftar Windows/Chrome/Edge dan tidak ada Android |
| `screenshots/07-integration-gagal.png` | `flutter test integration_test/app_test.dart -d chrome` | pesan `Web devices are not supported for integration tests yet.` |
| `screenshots/08-regression-before.png` | `Get-Content screenshots/11-regression-before-output.txt` | blok `Expected: exactly one matching candidate` dan `Some tests failed` |
| `screenshots/09-regression-after.png` | `flutter test test/regression_whitespace_title_test.dart` | `All tests passed!` |
| `screenshots/10-flutter-test.png` | `flutter test` | ringkasan `+19: All tests passed!` |
| `screenshots/11-analyze.png` | `flutter analyze` | `No issues found!` |
| `screenshots/12-coverage.png` | `flutter test --coverage` lalu `Get-Content screenshots/19-coverage-summary.txt` | `TOTAL: 74/74 (100.00%)` |
| `screenshots/13-app-berjalan.png` | `flutter run -d chrome` | halaman "Daftar tugas" dengan satu tugas yang ditambahkan |

Catatan: seluruh output teks mentah tersimpan di folder `screenshots/` dengan
akhiran `-output.txt` sebagai bukti tambahan.

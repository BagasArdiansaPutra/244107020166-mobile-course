# Week 11 - Optimasi Performa Aplikasi Nyata

Laporan praktikum Minggu 11 mata kuliah Pemrograman Mobile.
Project yang dioptimalkan adalah **`campus_notify`** (project Minggu 7,
`week7_clean_architecture`).

- Nama: **Bagas Ardiansa Putra**
- NIM: **244107020166**
- Package: `week11_performance`
- Branch pengerjaan: `main` (sesuai instruksi, tidak membuat branch baru)
- Status: **selesai, belum di-commit**

> Semua angka di README ini diambil dari `docs/metrics/before-metrics.json`
> dan `docs/metrics/after-metrics.json`. Grafik di `screenshots/` dirender
> ulang dari kedua file tersebut oleh `tool/render_profile.py`, jadi teks dan
> gambar tidak bisa saling bertentangan.

---

## Ringkasan hasil

Skenario: buka daftar pengumuman (1000 item, gambar 1200x1200) -> scroll cepat
8x -> buka detail #7 -> kembali -> pull-to-refresh -> scroll cepat 4x. Fase
*steady state* hanya menghitung frame skenario ini; startup/warm-up dilaporkan
terpisah sebagai *cold start*.

### Steady state

| Metrik | Before | After | Perubahan |
|---|---:|---:|---:|
| Frame terekam | 45 | **319** | +274 frame |
| Rata-rata build | 403,51 ms | **2,50 ms** | **-99,4%** |
| Rata-rata raster | 45,72 ms | **0,87 ms** | **-98,1%** |
| Rata-rata total frame | 523,39 ms | **3,84 ms** | **-99,3%** |
| p90 build | 777,40 ms | **5,70 ms** | -99,3% |
| p90 raster | 162,10 ms | **1,20 ms** | -99,3% |
| Build terburuk | 3400,20 ms | **13,40 ms** | -99,6% |
| Raster terburuk | 244,80 ms | **2,10 ms** | -99,1% |
| Frame jank | 34 / 45 (75,6%) | **0 / 319 (0%)** | **-34 frame** |
| Frame merah | 33 | **0** | **-33 frame** |
| Request skenario | 3 | **1** | -66,7% |
| Total request | 6 | **2** | -66,7% |

### Cold start

| Metrik | Before | After | Perubahan |
|---|---:|---:|---:|
| Frame terekam | 25 | 235 | +210 |
| Rata-rata build | 565,38 ms | **2,40 ms** | **-99,6%** |
| Rata-rata raster | 22,90 ms | 1,84 ms | -92,0% |
| Build terburuk | 4688,20 ms | 91,80 ms | -98,0% |
| Raster terburuk | 300,90 ms | 142,50 ms | -52,6% |
| Frame jank | 14 (13 merah, 1 kuning) | 4 (2 merah, 2 kuning) | -10 frame |

### Memori

| Titik ukur | Before | After | Perubahan |
|---|---:|---:|---:|
| Setelah daftar dibuka | 98,9 MB | 23,0 MB | -76,7% |
| Sebelum 5x navigasi (GC) | 141,3 MB | 19,5 MB | -86,2% |
| Sesudah 5x navigasi (GC) | 375,1 MB | 20,2 MB | **-94,6%** |
| Pertumbuhan 5x navigasi | **+233,9 MB** | **+0,7 MB** | leak teratasi |

Screenshot kunci:

| Baseline frame timeline | After frame timeline |
|---|---|
| ![Before profile](screenshots/before-profile.png) | ![After profile](screenshots/after-profile.png) |

| Baseline memory | After memory |
|---|---|
| ![Before memory](screenshots/before-memory.png) | ![After memory](screenshots/after-memory.png) |

---

## Struktur folder

```
11-week-11-performance-optimization/
├── lib/                     # aplikasi + harness profiling (main_perf.dart)
├── docs/
│   ├── performance-findings.md
│   ├── performance-report.md
│   └── metrics/             # before/after JSON + log capture + output analyze/test
├── screenshots/             # semua bukti gambar
├── assets/images/           # 60 gambar 1200x1200 untuk uji decode
├── test/                    # unit test (29 test)
├── tool/                    # capture_profile.js, render_profile.py, render_terminal.py
├── pubspec.yaml
└── README.md
```

Deliverable wajib (`lib/`, `docs/`, `README.md`, `screenshots/`) semuanya ada.

---

## Environment dan keterbatasan

![Environment](screenshots/environment.png)

- Flutter 3.47.2 (stable), Dart 3.13.2, DevTools 2.60.0
- Chrome 157, viewport **390x844** (emulasi ukuran ponsel)
- **Tidak ada emulator Android** (`flutter emulators` -> "No emulators available")
- **Visual Studio tidak terpasang**, sehingga Windows desktop toolchain tidak
  tersedia
- Karena itu profiling dijalankan memakai **Flutter web profile**:

```bash
flutter build web --profile -t lib/main_perf.dart \
  --dart-define=PERF_LABEL=after \
  --dart-define=PERF_AUTORUN=true
```

Angka absolut web tidak identik dengan Android, tetapi perbandingan
before/after valid karena memakai environment, skenario, viewport, dan build
mode yang sama. Detail metode ada di
[`docs/performance-report.md`](docs/performance-report.md).

---

## Cara menjalankan project

```bash
# 1. Dependency
flutter pub get

# 2. Analisis statis
flutter analyze

# 3. Format
dart format --output=none --set-exit-if-changed .

# 4. Unit test
flutter test

# 5. Jalankan aplikasi normal (butuh konfigurasi Firebase untuk web/Android)
flutter run

# 6. Reproduksi profiling otomatis (web profile)
flutter build web --profile -t lib/main_perf.dart \
  --dart-define=PERF_LABEL=after --dart-define=PERF_AUTORUN=true
python -m http.server 8080 --bind 127.0.0.1 --directory build/web

# terminal lain (butuh playwright terpasang)
node tool/capture_profile.js after
python tool/render_profile.py after
```

`lib/main_perf.dart` adalah entry point khusus profiling. Isinya menjalankan
skenario otomatis, mengumpulkan `FrameTiming`, mencetak `PERF_RESULT {...}`,
dan menulis checkpoint untuk screenshot. Aplikasi normal tetap memakai
`lib/main.dart`.

---

## Langkah 1 - Baseline profiling

**Skenario yang direkam:**

1. Buka daftar pengumuman (1000 item, masing-masing punya gambar 1200x1200).
2. Scroll cepat 8 kali (+-1100 px per langkah).
3. Buka detail pengumuman #7.
4. Kembali ke daftar.
5. Pull-to-refresh.
6. Scroll cepat 4 kali.
7. 5x buka detail #2..#6 lalu kembali (untuk uji memori).

**Metrik baseline (steady state, 45 frame):**

| Metrik | Nilai |
|---|---:|
| Rata-rata build | 403,51 ms |
| Rata-rata raster | 45,72 ms |
| Rata-rata total frame | 523,39 ms |
| p90 build | 777,40 ms |
| p90 raster | 162,10 ms |
| Build terburuk | 3400,20 ms |
| Raster terburuk | 244,80 ms |
| Frame jank | 34 (33 merah, 1 kuning) |
| Request selama skenario | 3 |
| Total request | 6 |
| Heap sesudah 5x navigasi | 375,1 MB |

**Cold start:** 25 frame, rata-rata build 565,38 ms, build terburuk 4688,20 ms,
14 frame jank (13 merah).

**Top area di flame timeline:** frame pertama daftar (build 3400,2 ms di steady
state dan 4688,2 ms di cold start), rebuild akibat timer 400 ms, dan lonjakan
raster saat gambar 1200x1200 di-decode (244,8-300,9 ms).

Bukti:

| Daftar baseline | Detail baseline | Flame timeline baseline |
|---|---|---|
| ![Before app](screenshots/before-app.png) | ![Before detail](screenshots/before-detail.png) | ![Before profile](screenshots/before-profile.png) |

Data mentah: [`docs/metrics/before-metrics.json`](docs/metrics/before-metrics.json)

Log eksekusi before & after: ![Profiling run](screenshots/profiling-run.png)

---

## Langkah 2 - Identifikasi masalah

Lima masalah ditemukan (detail + bukti di
[`docs/performance-findings.md`](docs/performance-findings.md)):

1. **Widget rebuild berlebih.** Timer jam di `HomePage` memanggil `setState`
   setiap 400 ms, sehingga seluruh daftar ikut dihitung ulang. Bukti: 33 frame
   merah, avg build 403,51 ms.
2. **List tidak memakai builder.** `ListView(children: ...)` membangun 1000
   kartu sekaligus. Bukti: build terburuk 3400,2 ms (steady) / 4688,2 ms
   (cold start); hanya 45 frame yang sempat terekam.
3. **Gambar besar tidak di-resize.** Aset 1200x1200 di-decode penuh untuk
   thumbnail 96x72. Bukti: heap 98,9 MB setelah daftar dibuka, raster 244,8 ms.
4. **Request API berulang tanpa cache.** Provider `autoDispose` + detail tanpa
   cache. Bukti: 3 request per skenario, 6 request total.
5. **Memory leak.** Timer dan `ScrollController` tidak dibuang di `dispose()`.
   Bukti: heap +233,9 MB setelah 5x navigasi.

---

## Langkah 3 - Optimasi yang diterapkan

| # | Teknik | File | Alasan |
|---|---|---|---|
| 1 | `SliverFixedExtentList` + `SliverChildBuilderDelegate` + window 120 item | `lib/features/announcements/presentation/pages/home_page.dart:90`, `:92`, `:33` | Hanya item terlihat yang dibangun; tinggi kartu tetap sehingga tidak perlu diukur |
| 2 | Ekstrak widget + `const` | `presentation/widgets/announcement_tile.dart:13`, `home_header.dart`, `fcm_debug_card.dart`, `detail_image.dart` | Rebuild scope kecil, alokasi lebih sedikit |
| 3 | Timer dipindah ke `LiveClock` + `dispose()` | `presentation/widgets/home_header.dart:33`, `:47`, `:53` | Hanya jam yang rebuild; timer tidak bocor |
| 4 | `cacheWidth`/`cacheHeight` | `announcement_tile.dart:53-54`, `detail_image.dart:20-21` | Decode 192x144 / 720x720, bukan 1200x1200 |
| 5 | `RepaintBoundary` | `announcement_tile.dart:31`, `detail_image.dart:16`, `home_header.dart:61` | Isolasi repaint |
| 6 | Riverpod `select` | `home_header.dart:77`, `fcm_debug_card.dart` | Rebuild hanya saat nilai berubah |
| 7 | Cache repository + stale-while-revalidate + single-flight | `data/repositories/announcement_repository_impl.dart:73`, `:81`, `:88` | Request kedua dari cache; data stale disegarkan di belakang |
| 8 | Provider keep-alive (bukan `autoDispose`) | `presentation/providers/announcement_providers.dart:24`, `:34` | Kembali dari detail tidak fetch ulang |
| 9 | Pull-to-refresh memaksa satu request | `home_page.dart:142`, `:145` | Data baru tanpa request ganda |
| 10 | Hapus `ScrollController` yang tidak dibuang | `home_page.dart:73` | Diganti `NotificationListener`; tidak ada resource bocor |

> Catatan `CachedNetworkImage`: project awal tidak memuat gambar dari jaringan,
> jadi sebagai gantinya saya menambahkan aset lokal besar (1200x1200) dan
> memakai `cacheWidth`/`cacheHeight`. Ini inti mekanisme yang sama dengan
> `CachedNetworkImage` + `memCacheWidth`/`memCacheHeight`, yaitu membatasi
> hasil decode dan menyimpan versi kecil di cache.

Contoh inti:

```dart
// Sebelum: semua kartu dibuat + seluruh halaman rebuild
ListView(children: [...items.map((item) => _buildCard(context, item))]);

// Sesudah: hanya item terlihat, tinggi tetap, dibangun lazy
SliverFixedExtentList(
  itemExtent: AnnouncementTile.tileExtent,
  delegate: SliverChildBuilderDelegate(
    (context, index) {
      final item = items[index];
      return AnnouncementTile(
        key: ValueKey<String>(item.id),
        announcement: item,
        onTap: () => context.push(AppRoute.announcementOf(item.id)),
      );
    },
    childCount: visible,
    addAutomaticKeepAlives: false,
    addRepaintBoundaries: false, // kartu punya RepaintBoundary sendiri
  ),
)
```

```dart
// Sebelum: decode penuh
Image.asset(item.imageAsset!, width: 96, height: 72)

// Sesudah: decode sesuai ukuran tampil
Image.asset(
  announcement.imageAsset!,
  width: 96,
  height: 72,
  cacheWidth: 192,
  cacheHeight: 144,
  fit: BoxFit.cover,
)
```

```dart
// Sebelum: autoDispose -> fetch ulang saat kembali dari detail
final announcementsProvider =
    FutureProvider.autoDispose<List<Announcement>>((ref) async { ... });

// Sesudah: keep-alive + cache repository (SWR)
final announcementsProvider = FutureProvider<List<Announcement>>((ref) async {
  final result = await ref.watch(getAnnouncementsProvider).call();
  ...
});
```

---

## Langkah 4 - Verifikasi profiling

Skenario diulang persis sama setelah optimasi.

| Metrik | Before | After | Perubahan |
|---|---:|---:|---:|
| Frame terekam | 45 | 319 | +274 |
| Rata-rata build | 403,51 ms | **2,50 ms** | **-99,4%** |
| Rata-rata raster | 45,72 ms | **0,87 ms** | **-98,1%** |
| Rata-rata total | 523,39 ms | **3,84 ms** | **-99,3%** |
| p90 build | 777,40 ms | 5,70 ms | -99,3% |
| p90 raster | 162,10 ms | 1,20 ms | -99,3% |
| Build terburuk | 3400,20 ms | 13,40 ms | -99,6% |
| Raster terburuk | 244,80 ms | 2,10 ms | -99,1% |
| Frame jank | 34 (75,6%) | **0 (0%)** | **-34 frame** |
| Frame merah | 33 | **0** | **-33 frame** |
| Frame kuning | 1 | 0 | -1 |
| Request skenario | 3 | **1** | -66,7% |
| Total request | 6 | **2** | -66,7% |

Jumlah frame naik karena frame selesai lebih cepat; dalam durasi skenario yang
sama, lebih banyak frame yang sempat dirender. Sisa jank hanya ada di fase cold
start (4 frame: 2 merah, 2 kuning), yaitu biaya startup/transisi, bukan scroll.

Tabel cold start lengkap ada di
[`docs/performance-report.md`](docs/performance-report.md#4-hasil-verifikasi-after).

Bukti after:

| Daftar | Setelah scroll (pagination) | Detail | Flame timeline |
|---|---|---|---|
| ![After app](screenshots/after-app.png) | ![After scrolled](screenshots/after-scrolled.png) | ![After detail](screenshots/after-detail.png) | ![After profile](screenshots/after-profile.png) |

Data mentah: [`docs/metrics/after-metrics.json`](docs/metrics/after-metrics.json)

---

## Langkah 5 - Memory profiling

Prosedur: ambil heap di halaman daftar, navigasi detail-kembali 5x, paksa GC
(`HeapProfiler.collectGarbage`), lalu bandingkan.

| Titik ukur | Before | After |
|---|---:|---:|
| Setelah daftar dibuka | 98,9 MB | 23,0 MB |
| Sebelum 5x navigasi (GC) | 141,3 MB | 19,5 MB |
| Sesudah 5x navigasi (GC) | 375,1 MB | 20,2 MB |
| Pertumbuhan | **+233,9 MB** | **+0,7 MB** |

| Before | After |
|---|---|
| ![Before memory](screenshots/before-memory.png) | ![After memory](screenshots/after-memory.png) |

**Penyebab dan perbaikan:** pertumbuhan terbesar berasal dari gambar
1200x1200 yang di-decode penuh. Setelah `cacheWidth`/`cacheHeight`, hanya
versi kecil yang disimpan. Timer jam yang sebelumnya tidak dibatalkan kini
dibatalkan di `dispose()`, dan `ScrollController` yang tidak terpakai dihapus.

---

## flutter analyze + flutter test

Ketiganya (analyze, format, test) dijalankan pada kode final dan **bersih**.

```text
$ flutter analyze
Analyzing 11-week-11-performance-optimization...
No issues found! (ran in 8.9s)
```

```text
$ dart format --output=none --set-exit-if-changed .
Formatted 37 files (0 changed)
```

```text
$ flutter test
00:05 +29: All tests passed!
```

| Analyze | Test |
|---|---|
| ![Analyze](screenshots/analyze.png) | ![Test](screenshots/test.png) |

Output lengkap: `docs/metrics/analyze-output.txt`,
`docs/metrics/format-output.txt`, `docs/metrics/test-output.txt`.

`integration_test/app_test.dart` berisi satu smoke test perangkat (daftar
benar-benar dirender lalu bisa di-scroll). Jalankan dengan
`flutter test integration_test -d <device>`; test ini butuh perangkat/emulator,
jadi tidak ikut di `flutter test` biasa.

Test yang relevan dengan optimasi ada di
`test/performance_optimization_test.dart`:

- request kedua dilayani cache (requestCount tetap 1),
- `forceRefresh` menembus cache,
- `fetchById` memakai cache daftar tanpa request tambahan,
- stale-while-revalidate menyegarkan cache di belakang layar,
- use case meneruskan `forceRefresh`.

---

## Daftar screenshot

| File | Isi |
|---|---|
| `screenshots/before-profile.png` | Frame timeline steady state baseline (45 frame, avg build 403,51 ms) |
| `screenshots/before-cold-start.png` | Frame timeline cold start baseline (25 frame, avg build 565,38 ms) |
| `screenshots/before-memory.png` | Heap baseline: 98,9 -> 141,3 -> 375,1 MB (+233,9 MB) |
| `screenshots/before-after-scenario.png` | Daftar baseline di awal skenario (1000 item sudah terbangun) |
| `screenshots/before-app.png` | Daftar baseline pada posisi scroll |
| `screenshots/before-detail.png` | Detail baseline (gambar penuh) |
| `screenshots/after-profile.png` | Frame timeline steady state after (319 frame, avg build 2,50 ms) |
| `screenshots/after-cold-start.png` | Frame timeline cold start after (235 frame, avg build 2,40 ms) |
| `screenshots/after-memory.png` | Heap after: 23,0 -> 19,5 -> 20,2 MB (+0,7 MB) |
| `screenshots/after-after-scenario.png` | Daftar after di awal skenario |
| `screenshots/after-app.png` | Daftar setelah optimasi |
| `screenshots/after-scrolled.png` | Infinite scroll/pagination bekerja |
| `screenshots/after-detail.png` | Detail setelah resize gambar |
| `screenshots/analyze.png` | `flutter analyze` bersih |
| `screenshots/test.png` | `flutter test` 29/29 lulus |
| `screenshots/environment.png` | Versi Flutter, device, dan bukti tidak ada emulator |
| `screenshots/profiling-run.png` | Log nyata profiling: build, capture, ringkasan PERF per run |

Catatan metodologi: panel Performance DevTools memerlukan interaksi UI yang
tidak bisa diotomasi headless di environment ini. Karena itu screenshot
`*-profile.png` dan `*-cold-start.png` dirender dari **data `FrameTiming` yang
sama** yang dipakai DevTools (bukan angka karangan). Sampel per frame tersimpan
di `docs/metrics/*.json` pada field `samples`.

`before-scrolled.png` sengaja tidak disertakan: pada capture baseline, daftar
belum selesai dibangun saat checkpoint scroll diambil sehingga gambarnya hanya
berisi indikator loading. Bukti baseline yang dipakai adalah
`before-after-scenario.png` dan `before-app.png`.

---

## Refleksi

### 1. Optimasi mana yang memberikan dampak terbesar dan mengapa?

Dua optimasi memberi dampak terbesar pada dimensi yang berbeda:

- **Frame time:** kombinasi `SliverFixedExtentList` + `SliverChildBuilderDelegate`,
  ekstraksi widget `const`, dan memindahkan timer ke `LiveClock`. Baseline
  membangun 1000 kartu dan me-rebuild seluruh halaman setiap 400 ms. Setelah
  perubahan, hanya ~20 item pertama (lalu bertambah saat scroll) yang dibangun,
  dan hanya widget jam yang rebuild. Ini yang menurunkan rata-rata build dari
  **403,51 ms menjadi 2,50 ms** dan frame merah dari **33 menjadi 0**.
- **Memori/raster:** `cacheWidth`/`cacheHeight` pada gambar. Baseline
  men-decode gambar 1200x1200 penuh untuk thumbnail 96x72. Setelah decode
  dibatasi 192x144 (dan 720x720 di detail), heap turun dari **375,1 MB menjadi
  20,2 MB** dan raster rata-rata turun **98,1%**.

Kalau harus memilih satu, **rebuild isolation + builder** paling terasa di
kelancaran scroll, sedangkan **resize gambar** paling terasa di memori dan
raster. Keduanya saling melengkapi.

### 2. Bagaimana Anda memverifikasi bahwa optimasi benar-benar bekerja (bukan placebo)?

- Memakai **skenario dan harness yang sama** sebelum dan sesudah, di build mode
  dan viewport yang sama.
- Metrik diambil dari `WidgetsBinding.instance.addTimingsCallback`
  (`FrameTiming`), bukan perasaan "kelihatan lebih halus".
- Membandingkan angka: avg build 403,51 -> 2,50 ms, jank 34 -> 0, merah 33 -> 0,
  heap 375,1 -> 20,2 MB, request 6 -> 2.
- Menambahkan **penghitung request** (`requestCount`) di repository dan unit
  test cache, sehingga klaim "tidak ada request ulang" bisa dibuktikan.
- Memaksa **GC** sebelum mengukur heap agar penurunan bukan sekadar sampah
  yang belum dibersihkan.
- Menjalankan `flutter analyze` dan `flutter test`; keduanya bersih/lulus.
- Mengulang run "after" empat kali; hasilnya konsisten (6,90 / 3,73 / 2,90 /
  3,04 / 2,50 ms), semuanya jauh di bawah baseline 403,51 ms.

### 3. Trade-off apa yang Anda hadapi (kompleksitas kode vs performa)?

- **Kompleksitas struktur:** satu halaman besar dipecah menjadi beberapa file
  widget. Lebih mudah di-rebuild secara terisolasi, tetapi jumlah file dan
  boilerplate bertambah.
- **Cache:** mempercepat dan mengurangi request, tetapi menambah risiko data
  basi. Saya memilih **stale-while-revalidate + TTL 30 detik** dan
  `forceRefresh` untuk pull-to-refresh agar data bisa dipaksa baru.
- **Pagination:** mempercepat render awal, tetapi menambah state
  `_visibleCount`, footer loading, dan logika "muat lebih banyak". Perilaku
  scroll juga berubah (infinite scroll).
- **Resize gambar:** memori jauh lebih hemat, tetapi kualitas gambar detail
  sedikit turun. Saya memakai 720 px untuk detail sebagai kompromi.
- **Profiling di web:** tidak bisa mengklaim angka FPS Android, hanya
  perbandingan relatif pada environment yang sama.

### 4. Kapan sebaiknya optimasi premature dihindari?

Optimasi premature sebaiknya dihindari ketika:

- **Belum ada baseline measurement.** Tanpa profiling, kita tidak tahu apakah
  masalahnya di build, raster, memori, atau jaringan. Pada kasus ini, tanpa
  data, orang mungkin hanya menambahkan `const` padahal masalah utamanya
  adalah 1000 widget dan decode gambar.
- **Data/daftar masih kecil.** Untuk 3-10 item, list non-builder tidak terasa;
  menambah pagination hanya menambah kompleksitas.
- **Kode berada di jalur yang jarang dipakai** (halaman pengaturan, satu kali
  startup) dan bukan hot path.
- **Biaya perawatan melebihi manfaat.** Cache yang rumit tanpa kebutuhan
  kesegaran data, atau micro-optimization yang mengorbankan keterbacaan,
  sering lebih mahal daripada manfaatnya.
- **Belum ada bukti regresi.** Optimasi sebaiknya diterapkan setelah profiling
  menunjukkan hot spot, lalu diverifikasi dengan pengukuran ulang. Pada
  project ini, urutannya memang: ukur -> temukan 5 masalah -> perbaiki ->
  ukur lagi.

---

## Catatan pengumpulan

- Pengerjaan dilakukan di branch `main`, tanpa membuat branch baru.
- Folder deliverable: `11-week-11-performance-optimization/` berisi `lib/`,
  `docs/`, `README.md`, dan `screenshots/`.
- Perubahan **belum di-commit** (sesuai instruksi).

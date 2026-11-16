# Laporan Performa - Week 11

Optimasi performa project `campus_notify` (Minggu 7) dengan profiling sebelum
dan sesudah perubahan.

- Nama: Bagas Ardiansa Putra
- NIM: 244107020166
- Package: `week11_performance`
- Baseline: `week7_clean_architecture` (salinan `campus_notify`)
- Data mentah: `docs/metrics/before-metrics.json`, `docs/metrics/after-metrics.json`

> Semua angka pada laporan ini diambil dari dua file JSON di atas. Grafik di
> `screenshots/` dirender ulang dari file yang sama oleh
> `tool/render_profile.py`, sehingga teks dan gambar tidak bisa berbeda.

## 1. Baseline metrics

Skenario: buka daftar -> scroll cepat -> buka detail -> kembali ->
pull-to-refresh, ditambah 5x navigasi detail-kembali untuk uji memori.

### Steady state

| Metrik | Baseline |
|---|---:|
| Frame terekam | 45 |
| Rata-rata build | **403,51 ms** |
| Rata-rata raster | **45,72 ms** |
| Rata-rata total frame | **523,39 ms** |
| p90 build | 777,40 ms |
| p90 raster | 162,10 ms |
| Build terburuk | 3400,20 ms |
| Raster terburuk | 244,80 ms |
| Frame jank | **34 / 45 (75,6%)** |
| Frame merah | **33** |
| Frame kuning | 1 |
| Request selama skenario | 3 |
| Total request (termasuk warm-up) | 6 |

### Cold start

| Metrik | Baseline |
|---|---:|
| Frame terekam | 25 |
| Rata-rata build | 565,38 ms |
| Rata-rata raster | 22,90 ms |
| Rata-rata total frame | 719,28 ms |
| p90 build | 1015,20 ms |
| Build terburuk | 4688,20 ms |
| Raster terburuk | 300,90 ms |
| Frame jank | 14 (13 merah, 1 kuning) |

### Memori

| Titik ukur | Baseline |
|---|---:|
| Setelah daftar dibuka | 98,9 MB |
| Sebelum navigasi (GC) | 141,3 MB |
| Sesudah 5x navigasi (GC) | **375,1 MB** |
| Pertumbuhan heap | **+233,9 MB** |

![Baseline frame timeline](../screenshots/before-profile.png)

![Baseline cold start](../screenshots/before-cold-start.png)

![Baseline heap](../screenshots/before-memory.png)

Screenshot aplikasi baseline:

| Daftar (awal) | Daftar (setelah scroll) | Detail |
|---|---|---|
| ![Baseline daftar](../screenshots/before-after-scenario.png) | ![Baseline app](../screenshots/before-app.png) | ![Baseline detail](../screenshots/before-detail.png) |

## 2. Temuan profiling

Rincian lengkap ada di [`performance-findings.md`](performance-findings.md).
Ringkasnya:

1. **Rebuild berlebih** - timer jam memanggil `setState` di level halaman
   setiap 400 ms sehingga seluruh daftar ikut di-rebuild. Bukti: 33 frame
   merah, avg build 403,51 ms.
2. **List tidak memakai builder** - `ListView(children: ...)` membangun semua
   kartu sekaligus. Bukti: build terburuk 3400,2 ms (steady state) dan
   4688,2 ms (cold start).
3. **Gambar besar tidak di-resize** - aset 1200x1200 di-decode penuh untuk
   thumbnail 96x72. Bukti: heap 98,9 MB setelah daftar dibuka, raster spike
   244,8 ms.
4. **Request berulang tanpa cache** - provider `autoDispose` dan detail tanpa
   cache. Bukti: 3 request per skenario, 6 request total.
5. **Memory leak** - timer dan `ScrollController` tidak dibuang di `dispose()`.
   Bukti: heap +233,9 MB setelah 5x navigasi.

## 3. Optimasi yang diterapkan

| # | Optimasi | Lokasi | Alasan |
|---|---|---|---|
| 1 | `SliverFixedExtentList` + `SliverChildBuilderDelegate` + window 120 item | `lib/features/announcements/presentation/pages/home_page.dart:90`, `:92`, `:33` | Hanya item terlihat yang dibangun; tinggi kartu tetap sehingga tidak perlu diukur |
| 2 | Ekstrak widget + `const` constructor | `widgets/announcement_tile.dart:13`, `widgets/home_header.dart`, `widgets/fcm_debug_card.dart`, `widgets/detail_image.dart` | Mengurangi scope rebuild dan alokasi objek |
| 3 | Timer jam dipindah ke `LiveClock` + `dispose()` | `widgets/home_header.dart:33`, `:47`, `:53` | Hanya jam yang rebuild, bukan seluruh daftar; timer tidak bocor |
| 4 | `cacheWidth`/`cacheHeight` | `widgets/announcement_tile.dart:53-54`, `widgets/detail_image.dart:20-21` | Decode 192x144 (thumbnail) dan 720x720 (detail), bukan 1200x1200 |
| 5 | `RepaintBoundary` | `widgets/announcement_tile.dart:31`, `widgets/detail_image.dart:16`, `widgets/home_header.dart:61` | Repaint satu kartu/gambar tidak memicu repaint area lain |
| 6 | Riverpod `select` | `widgets/home_header.dart:77`, `widgets/fcm_debug_card.dart` | Widget hanya rebuild saat nilai yang dipakai berubah |
| 7 | Repository cache + stale-while-revalidate + single-flight | `data/repositories/announcement_repository_impl.dart:73`, `:81`, `:88` | Request kedua dilayani cache; data stale disegarkan di belakang layar; request bersamaan digabung |
| 8 | Provider keep-alive (bukan `autoDispose`) | `presentation/providers/announcement_providers.dart:24`, `:34` | Kembali dari detail tidak memicu fetch ulang |
| 9 | Pull-to-refresh memaksa satu request | `presentation/pages/home_page.dart:142`, `:145` | Refresh tetap benar-benar mengambil data baru, tanpa request ganda |
| 10 | Hapus `ScrollController` yang tidak dibuang | `presentation/pages/home_page.dart:73` | Diganti `NotificationListener`; tidak ada resource yang bocor |

Catatan: `CachedNetworkImage` tidak dipakai karena project awal tidak memuat
gambar dari jaringan. Sebagai gantinya, aset lokal 1200x1200 ditambahkan dan
di-decode dengan `cacheWidth`/`cacheHeight`; mekanismenya sama dengan
`memCacheWidth`/`memCacheHeight` pada `CachedNetworkImage`, yaitu membatasi
ukuran hasil decode dan menyimpan versi kecil di cache.

### Contoh perubahan kunci

**Sebelum - semua kartu dibangun dan seluruh halaman rebuild:**

```dart
Timer.periodic(const Duration(milliseconds: 400), (_) {
  if (mounted) setState(() {});
});
...
...items.map((item) => _buildCard(context, item))
```

**Sesudah - builder sliver, tinggi tetap, dan rebuild terisolasi:**

```dart
CustomScrollView(
  slivers: [
    const SliverToBoxAdapter(child: HomeHeader()),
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
    ),
  ],
)
```

**Sesudah - jam hanya me-rebuild dirinya sendiri:**

```dart
class LiveClock extends StatefulWidget {
  ...
  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }
}
```

**Sebelum - decode gambar penuh:**

```dart
Image.asset(item.imageAsset!, width: 96, height: 72)
```

**Sesudah - decode sesuai ukuran tampil:**

```dart
Image.asset(
  announcement.imageAsset!,
  width: 96,
  height: 72,
  cacheWidth: 192,
  cacheHeight: 144,
  fit: BoxFit.cover,
)
```

**Sebelum - selalu request dan autoDispose:**

```dart
final announcementsProvider =
    FutureProvider.autoDispose<List<Announcement>>((ref) async { ... });
```

**Sesudah - keep-alive + cache repository:**

```dart
final announcementsProvider = FutureProvider<List<Announcement>>((ref) async {
  final result = await ref.watch(getAnnouncementsProvider).call();
  ...
});
```

## 4. Hasil verifikasi (after)

Skenario dan environment sama dengan baseline.

| Metrik | Before | After | Perubahan |
|---|---:|---:|---:|
| Frame terekam | 45 | 319 | +274 frame (frame selesai jauh lebih cepat) |
| Rata-rata build | 403,51 ms | **2,50 ms** | **-99,4%** |
| Rata-rata raster | 45,72 ms | **0,87 ms** | **-98,1%** |
| Rata-rata total | 523,39 ms | **3,84 ms** | **-99,3%** |
| p90 build | 777,40 ms | 5,70 ms | -99,3% |
| p90 raster | 162,10 ms | 1,20 ms | -99,3% |
| Build terburuk | 3400,20 ms | 13,40 ms | -99,6% |
| Raster terburuk | 244,80 ms | 2,10 ms | -99,1% |
| Frame jank | 34 (75,6%) | **0 (0%)** | **-34 frame / -75,6 poin persen** |
| Frame merah | 33 | **0** | **-33 frame** |
| Frame kuning | 1 | 0 | -1 |
| Request skenario | 3 | **1** | -66,7% |
| Total request | 6 | **2** | **-66,7%** |
| Heap setelah daftar dibuka | 98,9 MB | **23,0 MB** | -76,7% |
| Heap sebelum navigasi (GC) | 141,3 MB | **19,5 MB** | -86,2% |
| Heap sesudah 5x navigasi (GC) | 375,1 MB | **20,2 MB** | **-94,6%** |
| Pertumbuhan heap 5x navigasi | +233,9 MB | **+0,7 MB** | **leak teratasi** |

Cold start:

| Metrik | Before | After | Perubahan |
|---|---:|---:|---:|
| Frame terekam | 25 | 235 | +210 |
| Rata-rata build | 565,38 ms | **2,40 ms** | **-99,6%** |
| Rata-rata raster | 22,90 ms | 1,84 ms | -92,0% |
| Build terburuk | 4688,20 ms | 91,80 ms | -98,0% |
| Raster terburuk | 300,90 ms | 142,50 ms | -52,6% |
| Frame jank | 14 (13 merah, 1 kuning) | 4 (2 merah, 2 kuning) | -10 frame |

![After frame timeline](../screenshots/after-profile.png)

![After cold start](../screenshots/after-cold-start.png)

![After heap](../screenshots/after-memory.png)

Screenshot aplikasi setelah optimasi:

| Daftar (awal) | Setelah scroll (pagination) | Detail |
|---|---|---|
| ![After daftar](../screenshots/after-after-scenario.png) | ![After scroll](../screenshots/after-scrolled.png) | ![After detail](../screenshots/after-detail.png) |

**Interpretasi:**

- Frame jank turun dari 34 menjadi 0 pada steady state. Sisa jank hanya ada di
  fase cold start (4 frame), yaitu biaya transisi/startup, bukan scroll.
- Jumlah frame terekam naik dari 45 menjadi 319 karena frame selesai jauh lebih
  cepat; dalam durasi skenario yang sama lebih banyak frame yang sempat
  dirender.
- Total request turun dari 6 menjadi 2 karena detail dibaca dari cache dan
  provider tidak di-dispose saat pindah halaman.
- Heap setelah 5x navigasi tidak lagi bertumbuh; gambar sudah didecode pada
  ukuran kecil.

## 5. Memory profiling

Prosedur:

1. Buka halaman daftar, ambil metrik heap.
2. Navigasi detail -> kembali sebanyak 5 kali.
3. Paksa GC (`HeapProfiler.collectGarbage`) lalu bandingkan heap.

| Titik ukur | Before | After | Perubahan |
|---|---:|---:|---:|
| Setelah daftar dibuka | 98,9 MB | 23,0 MB | -76,7% |
| Sebelum 5x navigasi (GC) | 141,3 MB | 19,5 MB | -86,2% |
| Sesudah 5x navigasi (GC) | 375,1 MB | 20,2 MB | -94,6% |
| Pertumbuhan | **+233,9 MB** | **+0,7 MB** | **-233,2 MB** |

**Analisis:** pertumbuhan terbesar baseline berasal dari gambar 1200x1200 yang
di-decode penuh dan tetap berada di image cache saat berpindah halaman.
Setelah `cacheWidth`/`cacheHeight`, gambar yang disimpan hanya versi kecil.
Timer yang tidak dibatalkan juga diperbaiki dengan `dispose()`, sehingga tidak
ada lagi closure/state halaman yang tertahan.

## 6. Keterbatasan pengukuran

- Tidak ada emulator Android dan Visual Studio (Windows desktop toolchain)
  pada mesin ini, jadi profiling dijalankan di **Flutter web profile** +
  Chrome 157. Angka absolut tidak boleh dibandingkan langsung dengan Android,
  tetapi perbandingan before/after valid karena environment, viewport
  (390x844), skenario, dan build mode sama.
- Panel Performance DevTools membutuhkan interaksi UI yang tidak dapat
  diotomasi secara headless di environment ini. Karena itu
  `before-profile.png`/`after-profile.png` dibuat dari **data `FrameTiming`
  yang sama** yang dipakai DevTools, lalu dirender menjadi frame timeline +
  distribusi. Data mentah per frame tersedia di `docs/metrics/*.json`
  (`samples`).
- Pengukuran web memiliki variasi antar-run. Semua run yang tersimpan:

  | Run | Before (avg build / jank) | After (avg build / jank) |
  |---|---|---|
  | capture awal | - | 6,90 ms / 6 |
  | 1 | 154,82 ms / 37 | 3,73 ms / 4 |
  | 2 | 403,51 ms / 34 (kanonik) | 2,90 ms / 0 |
  | 3 | 521,34 ms / 35 | 3,04 ms / 0 |
  | run screenshot | - | 2,50 ms / 0 (kanonik) |

  Run "after" terburuk (6,90 ms) masih 22x lebih cepat dari run "before"
  terbaik (154,82 ms), jadi selisihnya bukan efek kebetulan satu run.
- `before-run2-metrics.json` identik byte-per-byte dengan
  `before-metrics.json` karena keduanya berasal dari capture yang sama; angka
  kanonik baseline memakai file tersebut.
- `requestCount` adalah penghitung request pada repository mock, bukan jumlah
  request HTTP nyata. Ini cukup untuk membuktikan cache dan single-flight
  bekerja tanpa jaringan eksternal.
- Screenshot `before-scrolled.png` tidak tersedia: pada capture baseline,
  daftar belum selesai dibangun saat checkpoint scroll diambil, sehingga
  gambarnya hanya berisi indikator loading. Bukti baseline yang dipakai adalah
  `before-after-scenario.png` (daftar penuh 1000 item) dan `before-app.png`.

## 7. Kesimpulan

Optimasi yang memberi dampak terbesar pada frame time adalah kombinasi
**builder + ekstraksi widget + rebuild terisolasi**: ketiganya menghapus
pekerjaan O(1000) yang sebelumnya terjadi setiap 400 ms. Optimasi yang memberi
dampak terbesar pada memori/raster adalah **resize gambar**: heap setelah 5x
navigasi turun dari 375,1 MB ke 20,2 MB dan raster rata-rata turun 98,1%.
Cache repository dan provider keep-alive menurunkan request dari 6 menjadi 2
untuk satu skenario penuh.

Semua perubahan diverifikasi dengan alat ukur yang sama, bukan dengan asumsi:
`flutter analyze` bersih, `flutter test` 29/29 lulus, dan data before/after
disimpan dalam bentuk JSON + grafik yang dirender dari JSON tersebut.

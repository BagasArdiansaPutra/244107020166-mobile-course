# Temuan Profiling - Week 11

Dokumen ini mencatat masalah performa yang ditemukan pada baseline
`campus_notify` (project Minggu 7) sebelum optimasi diterapkan.

- Nama: Bagas Ardiansa Putra
- NIM: 244107020166
- Project: `week11_performance` (salinan `campus_notify` Minggu 7)
- Metrik mentah: `docs/metrics/before-metrics.json`
- Grafik: `screenshots/before-profile.png`, `screenshots/before-memory.png`,
  `screenshots/before-cold-start.png`

Semua angka di dokumen ini diambil langsung dari file JSON di atas. Bila ada
perbedaan antara teks dan JSON, **JSON adalah sumber kebenaran**.

## Metode

Skenario yang direkam sama untuk baseline dan hasil optimasi:

1. Buka daftar pengumuman dan tunggu data termuat.
2. Scroll cepat 8 kali (masing-masing +-1100 px).
3. Buka detail pengumuman #7.
4. Kembali ke daftar.
5. Pull-to-refresh.
6. Scroll cepat 4 kali.
7. Untuk memori: buka detail #2..#6 lalu kembali, total 5 kali navigasi.

Data frame diambil dari `WidgetsBinding.instance.addTimingsCallback`
(`FrameTiming`), yaitu sumber data yang sama dengan panel Performance Flutter.
Heap diambil dari Chrome DevTools Protocol (`Performance.getMetrics` dan
`HeapProfiler.collectGarbage`).

Frame fase *cold start* (startup + load pertama + warm-up satu kali scroll dan
satu kali buka/tutup detail) dicatat terpisah dari *steady state* supaya biaya
inisialisasi engine tidak mencampur angka scroll.

> Catatan environment: mesin ini tidak memiliki emulator Android dan Visual
> Studio untuk Windows desktop. Karena itu profiling dijalankan memakai
> **Flutter web profile** (`flutter build web --profile`) di Chrome 157 dengan
> viewport 390x844. Angka absolut akan berbeda di perangkat Android, tetapi
> perbandingan before/after dilakukan pada environment, skenario, dan build
> mode yang sama.

## Ringkasan baseline

### Steady state (45 frame)

| Metrik | Nilai |
|---|---:|
| Frame terekam | 45 |
| Rata-rata build | 403,51 ms |
| Rata-rata raster | 45,72 ms |
| Rata-rata total frame | 523,39 ms |
| p90 build | 777,40 ms |
| p90 raster | 162,10 ms |
| Build terburuk | 3400,20 ms |
| Raster terburuk | 244,80 ms |
| Frame jank | 34 dari 45 (75,6%) |
| Frame merah (>33,3 ms) | 33 |
| Frame kuning (16,7-33,3 ms) | 1 |
| Request selama skenario | 3 |
| Total request (termasuk warm-up) | 6 |

### Cold start (25 frame)

| Metrik | Nilai |
|---|---:|
| Frame terekam | 25 |
| Rata-rata build | 565,38 ms |
| Rata-rata raster | 22,90 ms |
| Rata-rata total frame | 719,28 ms |
| p90 build | 1015,20 ms |
| Build terburuk | 4688,20 ms |
| Raster terburuk | 300,90 ms |
| Frame jank | 14 (13 merah, 1 kuning) |
| Request | 3 |

### Memori

| Titik ukur | Heap |
|---|---:|
| Setelah daftar dibuka | 98,9 MB |
| Sebelum 5x navigasi (setelah GC) | 141,3 MB |
| Sesudah 5x navigasi (setelah GC) | 375,1 MB |
| Pertumbuhan 5x navigasi | **+233,9 MB** |

![Frame timeline baseline](../screenshots/before-profile.png)

![Heap baseline](../screenshots/before-memory.png)

![Cold start baseline](../screenshots/before-cold-start.png)

## Temuan 1 - Widget rebuild berlebih

**Bukti:** rata-rata build 403,51 ms dan 33 dari 45 frame berwarna merah
(>33,3 ms) pada steady state. Frame terburuk 3400,2 ms; pada cold start satu
frame mencapai 4688,2 ms.

**Penyebab pada baseline:** `HomePage` adalah `ConsumerStatefulWidget` yang
menjalankan timer jam setiap 400 ms dan memanggil `setState` pada level
halaman. Akibatnya seluruh halaman, termasuk seluruh kartu pengumuman,
dihitung ulang 2,5 kali per detik. Halaman juga memakai
`ref.watch(announcementsProvider)` untuk seluruh payload, bukan `select`.

```dart
// BASELINE - lib/features/announcements/presentation/pages/home_page.dart
Timer.periodic(const Duration(milliseconds: 400), (_) {
  if (mounted) setState(() {});
});
```

**Dampak:** pekerjaan build tidak proporsional dengan perubahan yang benar-benar
terjadi (hanya teks jam yang berubah).

## Temuan 2 - List tidak menggunakan builder

**Bukti:** frame pertama fase steady state 3400,2 ms dan build terburuk cold
start 4688,2 ms. Jumlah frame yang terekam hanya 45 pada skenario yang sama,
artinya renderer tidak sempat menghasilkan frame baru karena setiap frame
memakan ratusan milidetik.

**Penyebab:** `ListView(children: [...])` membangun 1000 kartu sekaligus saat
halaman pertama kali dibangun.

```dart
// BASELINE
ListView(
  children: [
    _buildHeader(context),
    ...items.map((item) => _buildCard(context, item)),
  ],
)
```

**Dampak:** biaya build dan layout sebanding dengan jumlah data (O(1000)),
padahal layar hanya menampilkan ~7 kartu.

## Temuan 3 - Gambar besar tidak di-resize

**Bukti:** heap 98,9 MB hanya setelah daftar dibuka, dan 375,1 MB setelah 5x
navigasi detail-kembali. Raster terburuk 244,8 ms pada steady state dan 300,9 ms
pada cold start - pola khas decode gambar besar.

**Penyebab:** aset 1200x1200 di-decode penuh untuk thumbnail 96x72.

```dart
// BASELINE
Image.asset(item.imageAsset!, width: 96, height: 72)
```

**Dampak:** setiap gambar menempati memori ~5,5 MB (1200x1200x4 byte), dan
versi penuh itu tetap tinggal di image cache saat berpindah halaman.

## Temuan 4 - Request API berulang tanpa cache

**Bukti:** 3 request pada skenario utama dan total 6 request sampai akhir
skenario (termasuk warm-up). Setelah optimasi, skenario yang sama hanya
menghasilkan 1 request dengan total 2 request.

**Penyebab:** provider `autoDispose` dan detail tanpa cache; setiap kembali ke
daftar, provider di-dispose lalu fetch ulang.

**Dampak:** latensi buatan 120 ms terasa berulang, dan kuota backend terbuang
untuk data yang sama.

> Catatan: hitungan request *setelah* 5x navigasi tidak tersimpan pada file
> metrik baseline (hanya baris console `PERF_MEMORY_AFTER_NAV` yang dicetak
> tanpa diarsipkan ke file). Karena itu dokumen ini hanya mengklaim angka yang
> benar-benar ada di `before-metrics.json`.

## Temuan 5 - Memory leak pada timer dan controller

**Bukti:** heap naik dari 141,3 MB (sebelum navigasi, setelah GC) menjadi
375,1 MB (sesudah navigasi, setelah GC) - pertumbuhan **+233,9 MB** yang tidak
turun setelah `HeapProfiler.collectGarbage`.

**Penyebab:** `Timer.periodic` di `HomePage` tidak dibatalkan di `dispose()`,
dan `ScrollController` dibuat tetapi tidak pernah di-dispose. Setiap kali
halaman dibangun ulang, timer baru dibuat sambil menahan closure ke state lama.

**Dampak:** pertumbuhan memori linear terhadap jumlah navigasi; pada pemakaian
lama aplikasi akan di-kill sistem.

## Ringkasan pemetaan temuan -> optimasi

| Temuan | Optimasi yang diterapkan | Bukti setelah |
|---|---|---|
| 1. Rebuild berlebih | Timer dipindah ke widget `LiveClock` + `dispose()`; `select` hanya untuk jumlah item | avg build 403,51 -> 2,50 ms |
| 2. List tanpa builder | `SliverFixedExtentList` + `SliverChildBuilderDelegate` + window 120 item | frame terburuk 3400,2 -> 13,4 ms |
| 3. Gambar tidak di-resize | `cacheWidth`/`cacheHeight` 192x144 dan 720x720 | heap daftar 98,9 -> 23,0 MB |
| 4. Request berulang | Cache + stale-while-revalidate + single-flight + provider keep-alive | 6 -> 2 request |
| 5. Memory leak | `dispose()` pada timer; `ScrollController` dihapus, diganti `NotificationListener` | pertumbuhan +233,9 -> +0,7 MB |

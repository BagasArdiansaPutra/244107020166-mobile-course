import 'dart:async';

import '../../../../core/failures.dart';
import '../../domain/entities/announcement.dart';
import '../../domain/repositories/announcement_repository.dart';

/// Implementasi [AnnouncementRepository] dengan data mock in-memory.
///
/// Data dibuat banyak (1000 item) dan setiap item punya gambar besar
/// (1200x1200) supaya skenario profiling benar-benar menguji scroll, decode
/// gambar, dan rebuild.
///
/// Optimasi data layer:
/// - **cache + stale-while-revalidate**: data segar dikembalikan dari cache;
///   data kedaluwarsa tetap dikembalikan seketika sambil menyegarkan di
///   belakang layar;
/// - **single-flight**: beberapa pemanggil bersamaan berbagi satu request;
/// - **detail dari cache daftar**: `fetchById` tidak memanggil backend lagi
///   bila daftar sudah pernah dimuat.
class AnnouncementRepositoryImpl implements AnnouncementRepository {
  AnnouncementRepositoryImpl({
    this.latency = const Duration(milliseconds: 120),
    this.cacheTtl = const Duration(seconds: 30),
  });

  /// Latensi buatan untuk meniru request jaringan.
  final Duration latency;

  /// Umur cache sebelum dianggap stale.
  final Duration cacheTtl;

  /// Jumlah request yang benar-benar menyentuh "backend".
  ///
  /// Dipakai oleh harness profiling untuk membuktikan cache bekerja.
  int requestCount = 0;

  List<Announcement>? _cache;
  DateTime? _cachedAt;
  Future<({List<Announcement> announcements, Failure? failure})>? _inFlight;

  static final _items = List<Announcement>.unmodifiable(
    List.generate(1000, (index) {
      final number = index + 1;
      final image = (index % 60) + 1;
      return Announcement(
        id: '$number',
        title: 'Pengumuman #$number',
        body:
            'Informasi kampus nomor $number. Ketuk untuk membaca detail '
            'dan melihat lampiran gambar.',
        category: _categories[index % _categories.length],
        imageAsset:
            'assets/images/announcement_${image.toString().padLeft(2, '0')}.png',
      );
    }),
  );

  static final _byId = {for (final item in _items) item.id: item};

  static const _categories = ['Akademik', 'Beasiswa', 'Kemahasiswaan', 'Umum'];

  /// Jumlah item yang sedang tersimpan di cache.
  int get cacheSize => _cache?.length ?? 0;

  /// Menghapus cache, mis. saat logout.
  void invalidateCache() {
    _cache = null;
    _cachedAt = null;
  }

  @override
  Future<({List<Announcement> announcements, Failure? failure})>
  fetchAnnouncements({bool forceRefresh = false}) {
    final cache = _cache;
    if (!forceRefresh && cache != null) {
      final isFresh =
          _cachedAt != null && DateTime.now().difference(_cachedAt!) < cacheTtl;
      if (!isFresh) {
        // Stale-while-revalidate: UI tetap responsif, data diperbarui di
        // belakang layar untuk permintaan berikutnya.
        unawaited(_load());
      }
      return Future.value((announcements: cache, failure: null));
    }
    return _load();
  }

  Future<({List<Announcement> announcements, Failure? failure})> _load() {
    final inFlight = _inFlight;
    if (inFlight != null) return inFlight;
    final future = _fetchFromBackend();
    _inFlight = future;
    return future.whenComplete(() => _inFlight = null);
  }

  Future<({List<Announcement> announcements, Failure? failure})>
  _fetchFromBackend() async {
    requestCount++;
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    _cache = _items;
    _cachedAt = DateTime.now();
    return (announcements: _items, failure: null);
  }

  @override
  Future<({Announcement? announcement, Failure? failure})> fetchById(
    String id,
  ) async {
    if (_cache == null) {
      // Deep link ke detail sebelum daftar dimuat: muat daftar sekali saja.
      await _load();
    }
    final item = _byId[id];
    if (item != null) return (announcement: item, failure: null);
    return (
      announcement: null,
      failure: const LocalFailure('Pengumuman tidak ditemukan.'),
    );
  }
}

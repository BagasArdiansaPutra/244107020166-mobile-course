import '../../../../core/failures.dart';
import '../entities/announcement.dart';

/// Kontrak yang dibutuhkan domain untuk membaca pengumuman.
///
/// Interface tinggal di domain; implementasi (mock, HTTP, SQLite) tinggal di
/// layer data. Domain tidak tahu dari mana datanya berasal.
abstract class AnnouncementRepository {
  /// [forceRefresh] dipakai pull-to-refresh agar benar-benar meminta data
  /// baru, bukan mengembalikan cache.
  Future<({List<Announcement> announcements, Failure? failure})>
  fetchAnnouncements({bool forceRefresh = false});

  Future<({Announcement? announcement, Failure? failure})> fetchById(String id);
}

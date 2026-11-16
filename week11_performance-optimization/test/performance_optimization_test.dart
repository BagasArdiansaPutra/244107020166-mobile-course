import 'package:flutter_test/flutter_test.dart';

import 'package:week11_performance/core/failures.dart';
import 'package:week11_performance/features/announcements/data/repositories/announcement_repository_impl.dart';
import 'package:week11_performance/features/announcements/domain/entities/announcement.dart';
import 'package:week11_performance/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:week11_performance/features/announcements/domain/usecases/get_announcements.dart';

class _RecordingRepository implements AnnouncementRepository {
  bool? lastForceRefresh;

  @override
  Future<({List<Announcement> announcements, Failure? failure})>
  fetchAnnouncements({bool forceRefresh = false}) async {
    lastForceRefresh = forceRefresh;
    return (
      announcements: const [Announcement(id: '1', title: 'A', body: 'B')],
      failure: null,
    );
  }

  @override
  Future<({Announcement? announcement, Failure? failure})> fetchById(
    String id,
  ) async {
    return (
      announcement: const Announcement(id: '1', title: 'A', body: 'B'),
      failure: null,
    );
  }
}

void main() {
  group('AnnouncementRepositoryImpl cache', () {
    test('request kedua dilayani dari cache', () async {
      final repo = AnnouncementRepositoryImpl(latency: Duration.zero);

      final first = await repo.fetchAnnouncements();
      final second = await repo.fetchAnnouncements();

      expect(first.announcements, hasLength(1000));
      expect(second.announcements, hasLength(1000));
      expect(
        repo.requestCount,
        1,
        reason: 'cache harus mencegah request kedua',
      );
      expect(repo.cacheSize, 1000);
    });

    test('forceRefresh menembus cache sekali', () async {
      final repo = AnnouncementRepositoryImpl(latency: Duration.zero);
      await repo.fetchAnnouncements();

      await repo.fetchAnnouncements(forceRefresh: true);
      await repo.fetchAnnouncements(forceRefresh: true);

      expect(repo.requestCount, 3);
    });

    test('fetchById memakai cache daftar tanpa request tambahan', () async {
      final repo = AnnouncementRepositoryImpl(latency: Duration.zero);
      await repo.fetchAnnouncements();

      final detail = await repo.fetchById('7');

      expect(detail.announcement?.id, '7');
      expect(repo.requestCount, 1, reason: 'detail harus berasal dari cache');
    });

    test(
      'stale-while-revalidate menyegarkan cache di belakang layar',
      () async {
        final repo = AnnouncementRepositoryImpl(
          latency: Duration.zero,
          cacheTtl: Duration.zero,
        );
        await repo.fetchAnnouncements();

        await repo.fetchAnnouncements();
        await Future<void>.delayed(const Duration(milliseconds: 5));

        expect(repo.requestCount, 2);
      },
    );
  });

  group('GetAnnouncements', () {
    test('meneruskan forceRefresh ke repository', () async {
      final repo = _RecordingRepository();
      final result = await GetAnnouncements(repo).call(forceRefresh: true);

      expect(repo.lastForceRefresh, isTrue);
      expect(result.failure, isNull);
    });
  });
}

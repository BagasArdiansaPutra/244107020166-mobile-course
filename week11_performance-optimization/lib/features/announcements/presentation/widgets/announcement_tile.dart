import 'package:flutter/material.dart';

import '../../domain/entities/announcement.dart';

/// Satu baris daftar pengumuman.
///
/// Dioptimalkan:
/// - `const` constructor supaya tidak dibuat ulang saat parent rebuild;
/// - gambar di-decode pada ukuran tampil (`cacheWidth`/`cacheHeight`) alih-alih
///   1200x1200;
/// - `RepaintBoundary` supaya repaint satu kartu tidak memicu repaint kartu
///   lain di sekitarnya.
class AnnouncementTile extends StatelessWidget {
  const AnnouncementTile({
    super.key,
    required this.announcement,
    required this.onTap,
  });

  final Announcement announcement;
  final VoidCallback onTap;

  /// Tinggi kartu tetap (72 gambar + padding 8x2 + margin 8).
  ///
  /// Nilai tetap dipakai bersama `itemExtent` di [HomePage] supaya Flutter
  /// tidak perlu mengukur tinggi tiap anak saat scroll.
  static const double tileExtent = 104;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: tileExtent,
        child: Card(
          margin: const EdgeInsets.only(bottom: 8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(8),
              // Layout manual menggantikan ListTile: lebih sedikit kerja
              // layout per item, penting saat 10 item dibangun sekaligus.
              child: Row(
                children: [
                  SizedBox(
                    width: 96,
                    height: 72,
                    child: Image.asset(
                      announcement.imageAsset!,
                      width: 96,
                      height: 72,
                      // 96 x 72 logical @2x = 192 x 144 pixel decode.
                      cacheWidth: 192,
                      cacheHeight: 144,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.low,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          announcement.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${announcement.category} - ${announcement.body}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

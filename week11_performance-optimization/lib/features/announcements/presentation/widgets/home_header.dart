import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/announcement_providers.dart';

/// Header daftar. Semua bagian statis dipisah menjadi widget kecil `const`.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Pengumuman', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        const LiveClock(),
        const SizedBox(height: 8),
        const AnnouncementCount(),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Jam server yang hanya me-rebuild dirinya sendiri.
///
/// Baseline memakai `setState` di HomePage sehingga 1000 kartu ikut dihitung
/// ulang setiap 400 ms. Sekarang timer dipindah ke widget kecil, dibungkus
/// `RepaintBoundary`, dan dibatalkan di `dispose()`.
class LiveClock extends StatefulWidget {
  const LiveClock({super.key});

  @override
  State<LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<LiveClock> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Text(
        'Waktu server: ${_now.toIso8601String()}',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

/// Hanya mendengarkan jumlah item, bukan seluruh payload daftar.
class AnnouncementCount extends ConsumerWidget {
  const AnnouncementCount({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(
      announcementsProvider.select((state) => state.value?.length),
    );
    return Text('${count ?? 0} pengumuman');
  }
}

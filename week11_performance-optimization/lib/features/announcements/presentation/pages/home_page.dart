import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../infrastructure/network/api_error_mapper.dart';
import '../../../../routes.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../providers/announcement_providers.dart';
import '../widgets/announcement_tile.dart';
import '../widgets/fcm_debug_card.dart';
import '../widgets/home_header.dart';

/// Daftar pengumuman dengan `ListView.builder` + infinite scroll.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  static const _pageSize = 10;

  // Halaman pertama sengaja lebih kecil supaya frame pertama daftar tidak
  // membangun 20 kartu sekaligus. Sisanya dimuat lewat infinite scroll.
  static const _initialPageSize = 20;

  // Prefetch window: daftar langsung menyiapkan 120 item (12 halaman) supaya
  // scroll cepat tidak memicu batch build di tengah gesture. Widget tetap
  // dibangun lazy oleh ListView.builder, jadi tidak ada 120 kartu di memori.
  static const _prefetchWindow = 120;
  int _visibleCount = _initialPageSize;
  bool _prefetched = false;

  @override
  Widget build(BuildContext context) {
    final announcements = ref.watch(announcementsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Campus Notify'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            onPressed: () => ref.read(authStateProvider.notifier).logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: announcements.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(24),
            children: [Text(messageForError(error))],
          ),
          data: (items) {
            if (!_prefetched) {
              _prefetched = true;
              // Naikkan jendela setelah frame pertama daftar tampil, bukan
              // di tengah gesture scroll.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                setState(() {
                  _visibleCount = math.min(_prefetchWindow, items.length);
                });
              });
            }
            final visible = math.min(_visibleCount, items.length);
            return NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                _maybeLoadMore(notification, items.length);
                return false;
              },
              child: CustomScrollView(
                key: const PageStorageKey<String>('announcements'),
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  const SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                    sliver: SliverToBoxAdapter(child: HomeHeader()),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    // SliverFixedExtentList: tinggi kartu sudah diketahui,
                    // jadi scroll tidak perlu mengukur tiap anak.
                    sliver: SliverFixedExtentList(
                      itemExtent: AnnouncementTile.tileExtent,
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final item = items[index];
                          return AnnouncementTile(
                            key: ValueKey<String>(item.id),
                            announcement: item,
                            onTap: () =>
                                context.push(AppRoute.announcementOf(item.id)),
                          );
                        },
                        childCount: visible,
                        addAutomaticKeepAlives: false,
                        // Kartu sudah punya RepaintBoundary sendiri.
                        addRepaintBoundaries: false,
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: _ListFooter(visible: visible, total: items.length),
                    ),
                  ),
                  const SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: FcmDebugCard(),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _maybeLoadMore(ScrollNotification notification, int total) {
    if (notification.metrics.axis != Axis.vertical) return;
    if (notification.metrics.extentAfter > 400) return;
    if (_visibleCount >= total) return;
    setState(() {
      _visibleCount = math.min(_visibleCount + _pageSize, total);
    });
  }

  Future<void> _refresh() async {
    // Paksa backend, lalu baca ulang provider yang sekarang mengambil dari
    // cache segar (tidak menambah request kedua).
    await ref.read(getAnnouncementsProvider).call(forceRefresh: true);
    ref.invalidate(announcementsProvider);
    await ref.read(announcementsProvider.future);
    if (!mounted) return;
    setState(() {
      _visibleCount = _prefetchWindow;
      _prefetched = true;
    });
  }
}

class _ListFooter extends StatelessWidget {
  const _ListFooter({required this.visible, required this.total});

  final int visible;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: visible < total
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(
                'Semua $total pengumuman sudah ditampilkan',
                style: Theme.of(context).textTheme.bodySmall,
              ),
      ),
    );
  }
}

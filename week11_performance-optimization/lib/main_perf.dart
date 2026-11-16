import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/announcements/data/repositories/announcement_repository_impl.dart';
import 'features/announcements/presentation/providers/announcement_providers.dart';
import 'features/auth/domain/entities/auth_session.dart';
import 'features/auth/domain/repositories/session_repository.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'main.dart' as app;
import 'router.dart';
import 'routes.dart';

/// Entry point khusus profiling.
///
/// Jalankan dengan:
///   flutter run -d chrome --profile -t lib/main_perf.dart
///
/// Aplikasi akan otomatis menjalankan skenario:
/// buka daftar -> scroll cepat -> buka detail -> kembali -> pull-to-refresh,
/// lalu mencetak `PERF_RESULT {...}` ke console. Skrip
/// `tool/capture_profile.js` menangkap output tersebut dan menyimpan screenshot.
const bool _autoRun = bool.fromEnvironment('PERF_AUTORUN', defaultValue: true);
const String perfLabel = String.fromEnvironment(
  'PERF_LABEL',
  defaultValue: 'run',
);

/// Baseline memakai go (mengganti stack), versi optimasi memakai push/pop
/// agar state daftar tidak dibangun ulang saat kembali dari detail.
const bool perfBaselineNav = bool.fromEnvironment(
  'PERF_BASELINE',
  defaultValue: false,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final repository = AnnouncementRepositoryImpl(
    latency: const Duration(milliseconds: 120),
  );
  final container = ProviderContainer(
    overrides: [
      announcementRepositoryProvider.overrideWithValue(repository),
      sessionRepositoryProvider.overrideWithValue(_DemoSessionRepository()),
    ],
  );

  runApp(
    UncontrolledProviderScope(container: container, child: const app.MyApp()),
  );

  if (_autoRun) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_runScenario(container, repository));
    });
  } else {
    // Mode interaktif untuk screenshot manual.
    _log('PERF_INTERACTIVE_READY');
  }
}

class _DemoSessionRepository implements SessionRepository {
  @override
  Future<String?> readAccess() async => 'demo-access-token';

  @override
  Future<String?> readRefresh() async => 'demo-refresh-token';

  @override
  Future<void> save(AuthSession session) async {}

  @override
  Future<void> clear() async {}
}

Future<void> _runScenario(
  ProviderContainer container,
  AnnouncementRepositoryImpl repository,
) async {
  final coldTimings = <FrameTiming>[];
  final steadyTimings = <FrameTiming>[];
  final phaseTimings = <String, List<FrameTiming>>{};
  var collectSteady = false;
  var currentPhase = 'scroll1';
  void onTimings(List<FrameTiming> batch) {
    if (!collectSteady) {
      coldTimings.addAll(batch);
      return;
    }
    steadyTimings.addAll(batch);
    phaseTimings.putIfAbsent(currentPhase, () => []).addAll(batch);
  }

  WidgetsBinding.instance.addTimingsCallback(onTimings);

  final router = container.read(routerProvider);

  _log('PERF_BOOT label=$perfLabel');

  // === FASE COLD START ===
  // Startup + load daftar pertama + warm-up. Frame di fase ini dilaporkan
  // terpisah karena biaya inisialisasi engine/first paint bukan target
  // optimasi scroll.
  await Future<void>.delayed(const Duration(milliseconds: 1800));
  if (perfBaselineNav) {
    // Baseline membangun 1000 widget sekaligus; butuh waktu lebih lama
    // sebelum frame benar-benar stabil untuk di-screenshot.
    await Future<void>.delayed(const Duration(milliseconds: 3000));
  }
  _log('PERF_READY_LIST requests=${repository.requestCount}');

  // Beri waktu host mengambil screenshot daftar.
  await Future<void>.delayed(const Duration(milliseconds: 900));

  // Warm-up: satu kali scroll + buka/tutup detail. Tujuannya memanaskan
  // image cache, route, dan pagination. Frame warm-up masuk ke cold start,
  // bukan ke steady state.
  await _warmUp(router);

  final coldStart = _summarize(coldTimings);
  coldStart['label'] = perfLabel;
  coldStart['phase'] = 'cold_start';
  coldStart['requests'] = repository.requestCount;
  _log('PERF_COLD_START ${jsonEncode(coldStart)}');

  final requestsAtWarmup = repository.requestCount;
  collectSteady = true;
  _log('PERF_WARMUP_DONE requests=$requestsAtWarmup');

  // === FASE STEADY STATE ===
  // Mulai dari sini hanya frame skenario scroll/detail/refresh yang dihitung.
  currentPhase = 'scroll1';
  await _scrollFast(iterations: 8);
  _log('PERF_CHECKPOINT_SCROLLED');
  await Future<void>.delayed(const Duration(milliseconds: 600));

  currentPhase = 'detail';
  await _openDetail(router, '7');
  _log('PERF_CHECKPOINT_DETAIL');
  await Future<void>.delayed(const Duration(milliseconds: 1000));

  currentPhase = 'back';
  await _backHome(router);
  await Future<void>.delayed(const Duration(milliseconds: 600));

  currentPhase = 'refresh';
  await _refresh(container);

  currentPhase = 'scroll2';
  await _scrollFast(iterations: 4);

  final summary = _summarize(steadyTimings);
  summary['label'] = perfLabel;
  summary['phase'] = 'steady_state';
  summary['requests'] = repository.requestCount - requestsAtWarmup;
  summary['total_requests'] = repository.requestCount;
  _log('PERF_RESULT ${jsonEncode(summary)}');

  for (final entry in phaseTimings.entries) {
    final phase = _summarize(entry.value);
    phase['label'] = perfLabel;
    phase['phase'] = entry.key;
    _log('PERF_PHASE ${jsonEncode(phase)}');
  }

  _log('PERF_MEMORY_BEFORE_NAV');
  for (var i = 0; i < 5; i++) {
    await _openDetail(router, '${i + 2}');
    await Future<void>.delayed(const Duration(milliseconds: 220));
    await _backHome(router);
    await Future<void>.delayed(const Duration(milliseconds: 220));
  }
  _log('PERF_MEMORY_AFTER_NAV requests=${repository.requestCount}');
  await Future<void>.delayed(const Duration(seconds: 2));
  _log('PERF_SCENARIO_DONE');
}

Future<void> _warmUp(GoRouter router) async {
  final scrollable = _findScrollable();
  if (scrollable != null) {
    final position = scrollable.position;
    final target = math.min(position.maxScrollExtent, position.pixels + 600);
    if (target > position.pixels) {
      await position.animateTo(
        target,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await position.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }
  await _openDetail(router, '7');
  await Future<void>.delayed(const Duration(milliseconds: 350));
  await _backHome(router);
  await Future<void>.delayed(const Duration(milliseconds: 350));
}

Future<void> _scrollFast({required int iterations}) async {
  final scrollable = _findScrollable();
  if (scrollable == null) {
    _log('PERF_WARN scrollable-not-found');
    return;
  }
  final position = scrollable.position;
  for (var i = 0; i < iterations; i++) {
    final max = position.maxScrollExtent;
    var target = math.min(max, position.pixels + 1100);
    if (target <= position.pixels + 1) {
      // Sudah di ujung (mis. masih menunggu halaman berikutnya).
      await Future<void>.delayed(const Duration(milliseconds: 450));
      continue;
    }
    await position.animateTo(
      target,
      duration: const Duration(milliseconds: 170),
      curve: Curves.easeOut,
    );
  }
  await Future<void>.delayed(const Duration(milliseconds: 350));
}

Future<void> _openDetail(GoRouter router, String id) async {
  if (perfBaselineNav) {
    router.go(AppRoute.announcementOf(id));
  } else {
    router.push(AppRoute.announcementOf(id));
  }
  await Future<void>.delayed(const Duration(milliseconds: 700));
}

Future<void> _backHome(GoRouter router) async {
  if (perfBaselineNav) {
    router.go(AppRoute.home);
  } else if (router.canPop()) {
    // Tombol back memakai pop: daftar yang sudah ada tidak dibangun ulang.
    router.pop();
  } else {
    router.go(AppRoute.home);
  }
  await Future<void>.delayed(const Duration(milliseconds: 400));
}

Future<void> _refresh(ProviderContainer container) async {
  if (!perfBaselineNav) {
    await container.read(getAnnouncementsProvider).call(forceRefresh: true);
  }
  container.invalidate(announcementsProvider);
  await container.read(announcementsProvider.future);
  await Future<void>.delayed(const Duration(milliseconds: 400));
}

ScrollableState? _findScrollable() {
  ScrollableState? best;
  var bestExtent = -1.0;
  void visit(Element element) {
    if (element is StatefulElement) {
      final state = element.state;
      if (state is ScrollableState) {
        final position = state.position;
        if (position.hasContentDimensions &&
            position.maxScrollExtent > bestExtent) {
          best = state;
          bestExtent = position.maxScrollExtent;
        }
      }
    }
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return best;
}

Map<String, Object?> _summarize(List<FrameTiming> timings) {
  final usable = timings.where((t) => t.totalSpan > Duration.zero).toList();
  final build = <double>[];
  final raster = <double>[];
  final total = <double>[];
  final samples = <Map<String, double>>[];
  var jank = 0;
  var red = 0;
  var yellow = 0;
  for (final timing in usable) {
    final b = timing.buildDuration.inMicroseconds / 1000.0;
    final r = timing.rasterDuration.inMicroseconds / 1000.0;
    final t = timing.totalSpan.inMicroseconds / 1000.0;
    build.add(b);
    raster.add(r);
    total.add(t);
    samples.add({'build': _round(b), 'raster': _round(r), 'total': _round(t)});
    final slowest = math.max(b, r);
    if (slowest > 16.67) {
      jank++;
      if (slowest > 33.34) {
        red++;
      } else {
        yellow++;
      }
    }
  }
  double avg(List<double> values) =>
      values.isEmpty ? 0 : values.reduce((a, b) => a + b) / values.length;
  double p90(List<double> values) {
    if (values.isEmpty) return 0;
    final sorted = [...values]..sort();
    final index = math.min(sorted.length - 1, (sorted.length * 0.9).floor());
    return sorted[index];
  }

  double maxOf(List<double> values) =>
      values.isEmpty ? 0 : values.reduce(math.max);

  return {
    'frame_count': usable.length,
    'avg_build_ms': _round(avg(build)),
    'avg_raster_ms': _round(avg(raster)),
    'avg_total_ms': _round(avg(total)),
    'p90_build_ms': _round(p90(build)),
    'p90_raster_ms': _round(p90(raster)),
    'max_build_ms': _round(maxOf(build)),
    'max_raster_ms': _round(maxOf(raster)),
    'jank_frames': jank,
    'yellow_frames': yellow,
    'red_frames': red,
    'samples': samples,
  };
}

double _round(double value) => (value * 100).roundToDouble() / 100;

void _log(String message) {
  // ignore: avoid_print
  print(message);
}

/// Router asli adalah `GoRouter`; tipe ini hanya agar harness tidak perlu
/// mengimpor go_router secara langsung.
typedef GoRouterLike = dynamic;

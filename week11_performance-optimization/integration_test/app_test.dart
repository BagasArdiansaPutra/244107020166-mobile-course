import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:week11_performance/features/announcements/data/repositories/announcement_repository_impl.dart';
import 'package:week11_performance/features/announcements/presentation/providers/announcement_providers.dart';
import 'package:week11_performance/features/auth/domain/entities/auth_session.dart';
import 'package:week11_performance/features/auth/domain/repositories/session_repository.dart';
import 'package:week11_performance/features/auth/presentation/providers/auth_providers.dart';
import 'package:week11_performance/main.dart' as app;

/// Smoke test di perangkat/emulator: pastikan halaman daftar benar-benar
/// merender data pada runtime nyata (bukan hanya di `flutter test`).
///
/// Jalankan dengan:
///   flutter test integration_test -d device_id
///
/// Firebase sengaja tidak diinisialisasi di sini; sesi dan repository
/// di-override supaya test tidak butuh konfigurasi jaringan.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('daftar pengumuman tampil setelah data dimuat', (tester) async {
    final container = ProviderContainer(
      overrides: [
        announcementRepositoryProvider.overrideWithValue(
          AnnouncementRepositoryImpl(latency: Duration.zero),
        ),
        sessionRepositoryProvider.overrideWithValue(_DemoSessionRepository()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const app.MyApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Campus Notify'), findsOneWidget);
    expect(find.text('Pengumuman #1'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.text('Pengumuman #1'), findsNothing);
  });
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

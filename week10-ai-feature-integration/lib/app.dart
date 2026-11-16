import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme.dart';
import 'router.dart';

/// Root widget: `MaterialApp.router` yang dikendalikan GoRouter.
class AiPlaygroundApp extends ConsumerWidget {
  const AiPlaygroundApp({super.key, this.themeMode = ThemeMode.system});

  /// Mode tema. Default mengikuti sistem; harness screenshot memaksa light
  /// agar gambar dokumentasi konsisten.
  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'AI Playground',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/app_branding.dart';
import 'core/router/app_router.dart';
import 'core/sync/sync_engine.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_providers.dart';

/// Raíz de la aplicación: Material 3 + tema claro/oscuro + GoRouter + ciclo de sync.
class TutorAdaptativoApp extends ConsumerStatefulWidget {
  const TutorAdaptativoApp({super.key});

  @override
  ConsumerState<TutorAdaptativoApp> createState() => _TutorAdaptativoAppState();
}

class _TutorAdaptativoAppState extends ConsumerState<TutorAdaptativoApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(syncEngineProvider.notifier).syncNow();
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    // Mantiene el motor de sincronización activo mientras la app corre.
    ref.watch(syncEngineProvider);

    return MaterialApp.router(
      title: AppBranding.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}

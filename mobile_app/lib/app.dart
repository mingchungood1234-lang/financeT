import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/native/notification_bridge.dart';
import 'core/native/share_intent_handler.dart';
import 'core/network/offline_sync_queue.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class FinanceTApp extends ConsumerStatefulWidget {
  const FinanceTApp({super.key});

  @override
  ConsumerState<FinanceTApp> createState() => _FinanceTAppState();
}

class _FinanceTAppState extends ConsumerState<FinanceTApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(offlineSyncQueueProvider).initialize();
      await ref.read(notificationBridgeProvider).startListening();
      ref.read(shareIntentHandlerProvider).initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'FinanceT',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      routerConfig: router,
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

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
  StreamSubscription<List<SharedMediaFile>>? _shareSub;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(offlineSyncQueueProvider).initialize();
      await ref.read(notificationBridgeProvider).startListening();

      final shareHandler = ref.read(shareIntentHandlerProvider);
      shareHandler.initialize();
      _shareSub = shareHandler.sharedFilesStream.listen((files) {
        if (files.isEmpty) return;
        final first = files.first;
        ref.read(appRouterProvider).push(
          '/statements',
          extra: {
            'path': first.path,
            'name': p.basename(first.path),
          },
        );
      });
    });
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'FinanceT',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      themeMode: ThemeMode.light,
      routerConfig: router,
    );
  }
}

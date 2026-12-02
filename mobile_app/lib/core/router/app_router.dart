import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/analytics/presentation/screens/analytics_screen.dart';
import '../../features/onboarding/presentation/screens/setup_wizard_screen.dart';
import '../../features/statements/presentation/screens/statement_upload_screen.dart';
import '../../features/transactions/presentation/screens/dashboard_screen.dart';
import '../../features/transactions/presentation/screens/transactions_screen.dart';
import '../../features/transactions/presentation/widgets/quick_add_sheet.dart';
import '../theme/app_theme.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/dashboard',
    routes: [
      ShellRoute(
        builder: (context, state, child) => _MainShell(
          location: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (_, __) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/transactions',
            builder: (_, __) => const TransactionsScreen(),
          ),
          GoRoute(
            path: '/analytics',
            builder: (_, __) => const AnalyticsScreen(),
          ),
          GoRoute(
            path: '/setup',
            builder: (_, __) => const SetupWizardScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/statements',
        builder: (_, state) {
          final extra = state.extra as Map<String, String>?;
          return StatementUploadScreen(
            initialFilePath: extra?['path'],
            initialFilename: extra?['name'],
          );
        },
      ),
    ],
  );
});

class _MainShell extends StatelessWidget {
  const _MainShell({required this.location, required this.child});

  final String location;
  final Widget child;

  int get _selectedIndex {
    if (location.startsWith('/transactions')) return 1;
    if (location.startsWith('/analytics')) return 2;
    if (location.startsWith('/setup')) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final showQuickAddFab = !location.startsWith('/setup');

    return Scaffold(
      body: child,
      floatingActionButton: showQuickAddFab
          ? FloatingActionButton.extended(
              onPressed: () => QuickAddTransactionSheet.show(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Quick Add',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.borderColor, width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            switch (index) {
              case 0:
                context.go('/dashboard');
                break;
              case 1:
                context.go('/transactions');
                break;
              case 2:
                context.go('/analytics');
                break;
              case 3:
                context.go('/setup');
                break;
            }
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long_rounded),
              label: 'Ledger',
            ),
            NavigationDestination(
              icon: Icon(Icons.pie_chart_outline_rounded),
              selectedIcon: Icon(Icons.pie_chart_rounded),
              label: 'Analytics',
            ),
            NavigationDestination(
              icon: Icon(Icons.sync_outlined),
              selectedIcon: Icon(Icons.sync_rounded),
              label: 'Setup',
            ),
          ],
        ),
      ),
    );
  }
}

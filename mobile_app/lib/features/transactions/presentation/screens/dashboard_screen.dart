import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../budgets/presentation/widgets/budget_overview_card.dart';
import '../../domain/transaction_model.dart';
import '../providers/transaction_providers.dart';
import '../widgets/net_cash_flow_card.dart';
import '../widgets/provider_filter_bar.dart';
import '../widgets/transaction_tile.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(monthlySummaryProvider);
    final txAsync = ref.watch(transactionsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('FinanceT'),
        actions: [
          IconButton(
            tooltip: 'Import PDF / CSV Statement',
            icon: const Icon(Icons.upload_file_rounded),
            onPressed: () => context.push('/statements'),
          ),
          IconButton(
            tooltip: 'Sync & Setup Wizard',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => context.go('/setup'),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppTheme.calmTeal,
        onRefresh: () => ref.read(ledgerProvider.notifier).refresh(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            // 1. Deep Navy Hero Cash Flow Card
            summaryAsync.when(
              data: (summary) => NetCashFlowCard(summary: summary),
              loading: () => const _CardSkeleton(height: 185),
              error: (e, _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Unable to load summary: $e'),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 2. Live Recalculated Account Balances Strip (TNG, CIMB, Wise, HLB, Cash)
            summaryAsync.whenOrNull(
                  data: (summary) => _AccountBalancesStrip(balances: summary.providerBalances),
                ) ??
                const SizedBox.shrink(),
            const SizedBox(height: 14),

            // 3. Provider Filter Pills
            const ProviderFilterBar(),
            const SizedBox(height: 14),

            // 4. Needs Review Callout (Unlabeled DuitNow Transfers)
            summaryAsync.whenOrNull(
                  data: (summary) => summary.uncategorizedCount > 0
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              ref.read(uncategorizedOnlyProvider.notifier).state = true;
                              context.go('/transactions');
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: AppTheme.warningBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AppTheme.warningAmber.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.pending_actions_rounded,
                                      color: AppTheme.warningAmber),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${summary.uncategorizedCount} unlabeled transfer(s) need 1-tap review',
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.deepNavy,
                                      ),
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right_rounded,
                                      color: AppTheme.warningAmber),
                                ],
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ) ??
                const SizedBox.shrink(),

            // 5. Interactive Cash-Flow Trend Chart
            summaryAsync.when(
              data: (summary) => _CashFlowTrendCard(points: summary.dailyTrend),
              loading: () => const _CardSkeleton(height: 200),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 14),

            // 6. Monthly Category Budgets Card
            const BudgetOverviewCard(),
            const SizedBox(height: 14),

            // 7. Category Breakdown Donut Chart
            summaryAsync.when(
              data: (summary) => _CategoryDonutCard(slices: summary.categoryBreakdown),
              loading: () => const _CardSkeleton(height: 190),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 18),

            // 8. Recent Transactions
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Activity',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
                TextButton(
                  onPressed: () => context.go('/transactions'),
                  child: const Text('See All'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            txAsync.when(
              data: (items) {
                if (items.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('No transactions captured yet.')),
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final tx in items.take(6))
                      TransactionTile(
                        transaction: tx,
                        onRecategorize: (newCat) =>
                            ref.read(ledgerProvider.notifier).recategorize(tx.id, newCat),
                      ),
                  ],
                );
              },
              loading: () => const _CardSkeleton(height: 140),
              error: (e, _) => Text('Error loading transactions: $e'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountBalancesStrip extends StatelessWidget {
  const _AccountBalancesStrip({required this.balances});

  final List<ProviderBalance> balances;

  @override
  Widget build(BuildContext context) {
    if (balances.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final fmt = NumberFormat.currency(symbol: 'RM ', decimalDigits: 2);

    return SizedBox(
      height: 82,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: balances.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final item = balances[index];
          return Container(
            width: 148,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.cardSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: item.provider.brandColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.provider.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: AppTheme.secondaryText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  fmt.format(item.balance),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.tabularNumber(
                    theme.textTheme.titleSmall?.copyWith(
                      color: AppTheme.primaryText,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CashFlowTrendCard extends StatelessWidget {
  const _CashFlowTrendCard({required this.points});

  final List<DailyCashFlowPoint> points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (points.isEmpty) return const SizedBox.shrink();

    final outflowSpots = <FlSpot>[];
    for (var i = 0; i < points.length; i++) {
      outflowSpots.add(FlSpot(i.toDouble(), points[i].outflow));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '7-Day Spend Trend (MYR)',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.calmTealSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Outflow',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.calmTeal,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 148,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppTheme.borderColor,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        getTitlesWidget: (value, _) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= points.length) return const SizedBox.shrink();
                          return Text(
                            points[idx].date.substring(8),
                            style: AppTheme.tabularNumber(
                              theme.textTheme.labelSmall?.copyWith(color: AppTheme.secondaryText),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: outflowSpots,
                      isCurved: true,
                      color: AppTheme.calmTeal,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppTheme.calmTeal.withValues(alpha: 0.14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryDonutCard extends StatelessWidget {
  const _CategoryDonutCard({required this.slices});

  final List<CategorySlice> slices;

  static const _palette = [
    AppTheme.calmTeal,
    AppTheme.deepNavy,
    AppTheme.transferBlue,
    AppTheme.warningAmber,
    AppTheme.outflowRed,
    AppTheme.inflowGreen,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fmt = NumberFormat.currency(symbol: 'RM ', decimalDigits: 0);
    if (slices.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Category Breakdown',
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 120,
                  height: 120,
                  child: PieChart(
                    PieChartData(
                      centerSpaceRadius: 32,
                      sectionsSpace: 2,
                      sections: [
                        for (var i = 0; i < slices.length; i++)
                          PieChartSectionData(
                            value: slices[i].amount,
                            color: _palette[i % _palette.length],
                            radius: 22,
                            showTitle: false,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [
                      for (var i = 0; i < slices.length && i < 5; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: _palette[i % _palette.length],
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  slices[i].category,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppTheme.primaryText,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                fmt.format(slices[i].amount),
                                style: AppTheme.tabularNumber(
                                  theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primaryText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton({required this.height});
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppTheme.borderColor.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
      ),
    );
  }
}

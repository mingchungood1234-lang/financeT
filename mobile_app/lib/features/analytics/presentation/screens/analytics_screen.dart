import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../budgets/presentation/widgets/budget_overview_card.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../../transactions/presentation/widgets/provider_filter_bar.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(monthlySummaryProvider);
    final theme = Theme.of(context);
    final myrFmt = NumberFormat.currency(symbol: 'RM ', decimalDigits: 2);

    return Scaffold(
      appBar: AppBar(title: const Text('Analytics & Budgets')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          const ProviderFilterBar(),
          const SizedBox(height: 16),
          summaryAsync.when(
            data: (summary) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cash Flow Breakdown (${summary.month})',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Internal reloads are separated so true spend & income stay accurate.',
                            style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.secondaryText),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            height: 190,
                            child: BarChart(
                              BarChartData(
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
                                      getTitlesWidget: (v, _) {
                                        switch (v.toInt()) {
                                          case 0:
                                            return const Text('Inflow',
                                                style: TextStyle(fontWeight: FontWeight.w600));
                                          case 1:
                                            return const Text('Outflow',
                                                style: TextStyle(fontWeight: FontWeight.w600));
                                          case 2:
                                            return const Text('Reloads',
                                                style: TextStyle(fontWeight: FontWeight.w600));
                                          default:
                                            return const Text('');
                                        }
                                      },
                                    ),
                                  ),
                                ),
                                barGroups: [
                                  BarChartGroupData(
                                    x: 0,
                                    barRods: [
                                      BarChartRodData(
                                        toY: summary.totalInflow,
                                        color: AppTheme.inflowGreen,
                                        width: 36,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ],
                                  ),
                                  BarChartGroupData(
                                    x: 1,
                                    barRods: [
                                      BarChartRodData(
                                        toY: summary.totalOutflow,
                                        color: AppTheme.outflowRed,
                                        width: 36,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ],
                                  ),
                                  BarChartGroupData(
                                    x: 2,
                                    barRods: [
                                      BarChartRodData(
                                        toY: summary.internalTransferVolume,
                                        color: AppTheme.transferBlue,
                                        width: 36,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const BudgetOverviewCard(),
                  const SizedBox(height: 16),
                  Text(
                    'Spending by Category',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  for (final slice in summary.categoryBreakdown)
                    Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  slice.category,
                                  style: theme.textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  '${myrFmt.format(slice.amount)} (${slice.percentage.toStringAsFixed(1)}%)',
                                  style: AppTheme.tabularNumber(
                                    theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.primaryText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: (slice.percentage / 100).clamp(0.0, 1.0),
                                minHeight: 7,
                                backgroundColor: AppTheme.borderColor,
                                valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.calmTeal),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error loading analytics: $e'),
          ),
        ],
      ),
    );
  }
}

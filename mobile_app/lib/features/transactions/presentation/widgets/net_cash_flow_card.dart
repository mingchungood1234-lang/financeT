import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/transaction_model.dart';

/// Deep Navy (#0F172A) Hero Cash Flow Card with Calm Teal accents and high-contrast
/// WCAG tabular currency formatting, excluding paired internal reloads.
class NetCashFlowCard extends StatelessWidget {
  const NetCashFlowCard({super.key, required this.summary});

  final MonthlyCashFlowSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currencyFmt = NumberFormat.currency(symbol: 'RM ', decimalDigits: 2);
    final isPositive = summary.netCashFlow >= 0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.deepNavy,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF1E293B)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.deepNavy.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Monthly Net Cash Flow',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: const Color(0xFFCBD5E1),
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.calmTeal.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppTheme.calmTeal.withValues(alpha: 0.5)),
                ),
                child: Text(
                  summary.month,
                  style: AppTheme.tabularNumber(
                    theme.textTheme.labelSmall?.copyWith(
                      color: AppTheme.calmTealSoft,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${isPositive ? '+' : ''}${currencyFmt.format(summary.netCashFlow)}',
            style: AppTheme.tabularNumber(
              theme.textTheme.headlineMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _FlowStat(
                  label: 'True Inflow',
                  amount: currencyFmt.format(summary.totalInflow),
                  fgColor: const Color(0xFF34D399),
                  bgColor: const Color(0xFF059669).withValues(alpha: 0.18),
                  icon: Icons.south_west_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _FlowStat(
                  label: 'True Outflow',
                  amount: currencyFmt.format(summary.totalOutflow),
                  fgColor: const Color(0xFFFB7185),
                  bgColor: const Color(0xFFE11D48).withValues(alpha: 0.18),
                  icon: Icons.north_east_rounded,
                ),
              ),
            ],
          ),
          if (summary.internalTransferVolume > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.swap_horiz_rounded, size: 15, color: Color(0xFF38BDF8)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Excludes ${currencyFmt.format(summary.internalTransferVolume)} in internal wallet reloads',
                      style: AppTheme.tabularNumber(
                        theme.textTheme.bodySmall?.copyWith(color: const Color(0xFFCBD5E1)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FlowStat extends StatelessWidget {
  const _FlowStat({
    required this.label,
    required this.amount,
    required this.fgColor,
    required this.bgColor,
    required this.icon,
  });

  final String label;
  final String amount;
  final Color fgColor;
  final Color bgColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
            child: Icon(icon, size: 16, color: fgColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(color: const Color(0xFF94A3B8)),
                ),
                const SizedBox(height: 2),
                Text(
                  amount,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.tabularNumber(
                    theme.textTheme.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

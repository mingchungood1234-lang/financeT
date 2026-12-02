import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/transaction_model.dart';
import 'quick_add_sheet.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    required this.onRecategorize,
  });

  final FinanceTransaction transaction;
  final ValueChanged<String> onRecategorize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timeStr = DateFormat('HH:mm').format(transaction.occurredAt);
    final isInflow = transaction.direction == TransactionDirection.inflow;
    final isTransfer = transaction.direction == TransactionDirection.internalTransfer;
    final needsReview = transaction.category == 'Uncategorized' && !isTransfer;

    final Color badgeFg;
    final Color badgeBg;
    final String sign;

    if (isTransfer) {
      badgeFg = AppTheme.transferBlue;
      badgeBg = AppTheme.transferBg;
      sign = '⇄ ';
    } else if (isInflow) {
      badgeFg = AppTheme.inflowGreen;
      badgeBg = AppTheme.inflowBg;
      sign = '+';
    } else {
      badgeFg = AppTheme.outflowRed;
      badgeBg = AppTheme.outflowBg;
      sign = '-';
    }

    final myrFmt = NumberFormat.currency(symbol: 'RM ', decimalDigits: 2);

    return Dismissible(
      key: ValueKey('tx_${transaction.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        final chosen = await _showCategoryPicker(context, transaction.category);
        if (chosen != null) {
          onRecategorize(chosen);
        }
        return false;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: AppTheme.calmTeal,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.label_outline_rounded, color: Colors.white),
            SizedBox(width: 6),
            Text(
              'Recategorize',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          leading: CircleAvatar(
            backgroundColor: needsReview ? AppTheme.warningBg : badgeBg,
            child: Icon(
              AppCategories.iconFor(transaction.category),
              color: needsReview ? AppTheme.warningAmber : badgeFg,
              size: 20,
            ),
          ),
          title: Text(
            transaction.merchantOrCounterparty,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppTheme.primaryText,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: transaction.provider.brandColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    transaction.provider.apiCode,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: transaction.provider.foregroundColor,
                    ),
                  ),
                ),
                if (needsReview)
                  GestureDetector(
                    onTap: () async {
                      final chosen = await _showCategoryPicker(context, transaction.category);
                      if (chosen != null) onRecategorize(chosen);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.warningBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: AppTheme.warningAmber.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Text(
                        'Needs Review',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.warningAmber,
                        ),
                      ),
                    ),
                  )
                else
                  Text(
                    '${transaction.category} • $timeStr',
                    style: theme.textTheme.bodySmall?.copyWith(color: AppTheme.secondaryText),
                  ),
              ],
            ),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$sign${myrFmt.format(transaction.myrEquivalent)}',
                  style: AppTheme.tabularNumber(
                    theme.textTheme.titleSmall?.copyWith(
                      color: badgeFg,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              if (transaction.currency != 'MYR') ...[
                const SizedBox(height: 2),
                Text(
                  '${transaction.currency} ${transaction.amount.toStringAsFixed(2)}',
                  style: AppTheme.tabularNumber(
                    theme.textTheme.labelSmall?.copyWith(color: AppTheme.secondaryText),
                  ),
                ),
              ],
            ],
          ),
          // Tap opens full Edit / Delete sheet with automatic balance recalculation
          onTap: () => QuickAddTransactionSheet.show(context, existing: transaction),
        ),
      ),
    );
  }

  Future<String?> _showCategoryPicker(BuildContext context, String current) {
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text(
                '1-Tap Recategorize',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              for (final cat in AppCategories.all)
                ListTile(
                  leading: Icon(AppCategories.iconFor(cat), color: AppTheme.deepNavy),
                  title: Text(cat),
                  trailing: cat == current
                      ? const Icon(Icons.check_circle_rounded, color: AppTheme.calmTeal)
                      : null,
                  onTap: () => Navigator.pop(ctx, cat),
                ),
            ],
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../providers/transaction_providers.dart';

class ProviderFilterBar extends ConsumerWidget {
  const ProviderFilterBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedProviderFilterProvider);

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _FilterPill(
            label: 'All',
            isSelected: selected == null,
            activeColor: AppTheme.deepNavy,
            activeForeground: Colors.white,
            showLiveBadge: false,
            onTap: () => ref.read(selectedProviderFilterProvider.notifier).state = null,
          ),
          const SizedBox(width: 8),
          for (final provider in FinanceProvider.values) ...[
            _FilterPill(
              label: provider.displayName,
              isSelected: selected == provider,
              activeColor: provider.brandColor,
              activeForeground: provider.foregroundColor,
              showLiveBadge: provider.isAutomatedChannel,
              onTap: () => ref.read(selectedProviderFilterProvider.notifier).state = provider,
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.isSelected,
    required this.activeColor,
    required this.activeForeground,
    required this.showLiveBadge,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final Color activeColor;
  final Color activeForeground;
  final bool showLiveBadge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : AppTheme.cardSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected ? activeColor : AppTheme.borderColor,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showLiveBadge) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: isSelected ? activeForeground : AppTheme.inflowGreen,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: isSelected ? activeForeground : AppTheme.primaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

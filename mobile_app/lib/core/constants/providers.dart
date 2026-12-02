import 'package:flutter/material.dart';

enum FinanceProvider {
  tng('TNG', 'TNG eWallet', Color(0xFF005EB8), 'my.com.tngdigital.ewallet', 'tngd://'),
  cimb('CIMB', 'CIMB', Color(0xFFED1C24), 'com.cimbmalaysia.octo', 'cimbocto://'),
  wise('WISE', 'Wise', Color(0xFF9FE870), 'com.transferwise.android', 'wise://'),
  hlb('HLB', 'HLB', Color(0xFF002D72), 'my.com.hongleong.hlbconnect', 'hlbconnect://'),
  cash('CASH', 'Cash', Color(0xFF0D9488), '', '');

  const FinanceProvider(
    this.apiCode,
    this.displayName,
    this.brandColor,
    this.androidPackage,
    this.iosUrlScheme,
  );

  final String apiCode;
  final String displayName;
  final Color brandColor;
  final String androidPackage;
  final String iosUrlScheme;

  bool get isAutomatedChannel => this != FinanceProvider.cash;

  Color get foregroundColor =>
      this == FinanceProvider.wise ? const Color(0xFF163300) : Colors.white;

  static List<FinanceProvider> get automatedProviders =>
      values.where((p) => p.isAutomatedChannel).toList();

  static FinanceProvider fromCode(String code) {
    return FinanceProvider.values.firstWhere(
      (p) => p.apiCode == code.toUpperCase(),
      orElse: () => FinanceProvider.tng,
    );
  }
}

class ForwardingEndpoints {
  static const String gmailForwardingSettings =
      'https://mail.google.com/mail/u/0/#settings/fwdandpop';
  static const String outlookForwardingSettings =
      'https://outlook.live.com/mail/0/options/mail/forwarding';
  static const String icloudMailSettings = 'https://www.icloud.com/mail';

  static const String defaultBankFilterQuery =
      'from:(tngdigital.com.my OR cimbclicks.com.my OR wise.com OR hongleong.com.my)';
}

class AppCategories {
  static const List<String> all = [
    'Food & Dining',
    'Groceries',
    'Transport & Tolls',
    'Shopping',
    'Bills & Utilities',
    'Health & Wellness',
    'Salary & Income',
    'Wallet Reload / Transfer',
    'Uncategorized',
  ];

  static const List<String> budgetable = [
    'Food & Dining',
    'Groceries',
    'Transport & Tolls',
    'Shopping',
    'Bills & Utilities',
    'Health & Wellness',
  ];

  static IconData iconFor(String category) {
    switch (category) {
      case 'Food & Dining':
        return Icons.restaurant_rounded;
      case 'Groceries':
        return Icons.shopping_cart_rounded;
      case 'Transport & Tolls':
        return Icons.directions_car_rounded;
      case 'Shopping':
        return Icons.shopping_bag_rounded;
      case 'Bills & Utilities':
        return Icons.receipt_long_rounded;
      case 'Health & Wellness':
        return Icons.favorite_rounded;
      case 'Salary & Income':
        return Icons.account_balance_wallet_rounded;
      case 'Wallet Reload / Transfer':
        return Icons.swap_horiz_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }
}

import type { TransactionDirection } from '../types/domain.js';

interface CategoryRule {
  category: string;
  pattern: RegExp;
}

const RULES: CategoryRule[] = [
  {
    category: 'Food & Dining',
    pattern:
      /\b(grabfood|foodpanda|zus|starbucks|kopi|kopitiam|mcdonald|kfc|nasi|mamak|cafe|restaurant|bakery|tealive|chagee|mixue|oriental|secret recipe|sushi|ramen|bistro|kitchen|grill|burger|pizza)\b/i,
  },
  {
    category: 'Groceries',
    pattern:
      /\b(jaya grocer|village grocer|aeon|lotus|mydin|99 speedmart|speedmart|kk mart|familymart|7-eleven|7 eleven|giant|econsave|ben's independent|mercato|grocer)\b/i,
  },
  {
    category: 'Transport & Tolls',
    pattern:
      /\b(grab|rapidkl|mrt|lrt|ktmb|plus|touch 'n go rfid|rfid|toll|petronas|shell|petron|caltex|bhp|parking|setel|airasia|malaysia airlines|batik air)\b/i,
  },
  {
    category: 'Shopping',
    pattern:
      /\b(shopee|lazada|uniqlo|h&m|zara|mr diy|ikea|watson|guardian|sephora|apple\.com|decathlon|padini|zalora|tiktok shop)\b/i,
  },
  {
    category: 'Bills & Utilities',
    pattern:
      /\b(tnb|tenaga nasional|unifi|maxis|celcom|digi|u mobile|time dotcom|indah water|air selangor|syabas|astro|netflix|spotify|icloud|google one|youtube premium|openai|claude)\b/i,
  },
  {
    category: 'Health & Wellness',
    pattern:
      /\b(clinic|klinik|hospital|pharmacy|farmasi|dental|big pharmacy|caring pharmacy|alpro|fitness|gym)\b/i,
  },
  {
    category: 'Salary & Income',
    pattern: /\b(salary|payroll|gaji|dividend|bonus|commission|reimbursement)\b/i,
  },
];

export function categorizeTransaction(
  merchant: string,
  direction: TransactionDirection
): string {
  if (direction === 'INTERNAL_TRANSFER') {
    return 'Wallet Reload / Transfer';
  }

  for (const rule of RULES) {
    if (rule.pattern.test(merchant)) {
      return rule.category;
    }
  }

  // DuitNow P2P transfers or unrecognized merchants stay Uncategorized
  // so they surface in the "Uncategorized Review" queue in Flutter.
  return 'Uncategorized';
}

import type { ParsedTransaction } from '../types/domain.js';
import { categorizeTransaction } from '../utils/categorizer.js';
import { convertToMyr, normalizeCurrency } from '../utils/fx.js';
import {
  cleanMerchant,
  extractReference,
  parseAmountString,
  type ParserInput,
  type ProviderParser,
} from './types.js';

/**
 * Hong Leong Bank (HLB Connect) Parser
 * Handles HLB Connect Mobile Alert push strings for debit/credit card spends,
 * DuitNow QR/transfers, and account credits.
 */
export const hlbParser: ProviderParser = {
  provider: 'HLB',

  parse(input: ParserInput): ParsedTransaction | null {
    const combined = [input.title, input.subject, input.body]
      .filter(Boolean)
      .join(' ')
      .replace(/\s+/g, ' ')
      .trim();

    const occurredAt = input.receivedAt ?? new Date();
    const referenceNo = extractReference(combined);

    // 1. Account Credit / Incoming DuitNow => INFLOW
    const creditMatch = combined.match(
      /(?:credited\s+with|received|incoming\s+duitnow(?:\s+of)?)\s+(?:RM|MYR)\s*([\d,]+\.\d{2})(?:\s+from\s+(.+?))?(?:\s+(?:on|via|ref|reference|\.)|$)/i
    );
    if (creditMatch) {
      const amount = parseAmountString(creditMatch[1]);
      const sender = cleanMerchant(creditMatch[2], 'HLB Incoming Credit');
      return {
        provider: 'HLB',
        direction: 'INFLOW',
        amount,
        currency: 'MYR',
        myrEquivalent: amount,
        merchantOrCounterparty: sender,
        category: categorizeTransaction(sender, 'INFLOW'),
        referenceNo,
        occurredAt,
        accountLabel: 'HLB Connect',
        confidence: 0.94,
        parserUsed: 'hlb_regex_inflow',
      };
    }

    // 2. Debit / Credit Card Spend ("HLB Alert: MYR 68.50 spent on your HLB Card ending 4821 at JAYA GROCER")
    const cardMatch = combined.match(
      /(RM|MYR|USD|SGD|EUR|GBP|AUD)\s*([\d,]+\.\d{2})\s+(?:was\s+)?(?:spent|charged|used)(?:\s+on\s+your\s+HLB[^@]*?)?\s+at\s+(.+?)(?:\s+(?:on|ref|reference|\.)|$)/i
    );
    if (cardMatch) {
      const currency = normalizeCurrency(cardMatch[1]);
      const amount = parseAmountString(cardMatch[2]);
      const merchant = cleanMerchant(cardMatch[3], 'HLB Card Merchant');
      return {
        provider: 'HLB',
        direction: 'OUTFLOW',
        amount,
        currency,
        myrEquivalent: convertToMyr(amount, currency),
        merchantOrCounterparty: merchant,
        category: categorizeTransaction(merchant, 'OUTFLOW'),
        referenceNo,
        occurredAt,
        accountLabel: 'HLB Card',
        confidence: 0.95,
        parserUsed: 'hlb_regex_card',
      };
    }

    // 3. DuitNow QR / Outgoing Transfer ("DuitNow QR payment of RM18.90 to ORIENTAL KOPI")
    const transferMatch = combined.match(
      /(?:duitnow(?:\s+qr)?(?:\s+payment)?|transfer|payment|fp[x]?)\s+(?:of\s+)?(?:RM|MYR)\s*([\d,]+\.\d{2})\s+(?:to|at)\s+(.+?)(?:\s+(?:is\s+successful|was\s+successful|on|ref|reference|\.)|$)/i
    );
    if (transferMatch) {
      const amount = parseAmountString(transferMatch[1]);
      const merchant = cleanMerchant(transferMatch[2], 'HLB DuitNow Recipient');
      return {
        provider: 'HLB',
        direction: 'OUTFLOW',
        amount,
        currency: 'MYR',
        myrEquivalent: amount,
        merchantOrCounterparty: merchant,
        category: categorizeTransaction(merchant, 'OUTFLOW'),
        referenceNo,
        occurredAt,
        accountLabel: 'HLB Connect',
        confidence: 0.93,
        parserUsed: 'hlb_regex_transfer',
      };
    }

    return null;
  },
};

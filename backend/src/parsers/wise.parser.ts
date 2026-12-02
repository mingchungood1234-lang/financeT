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
 * Wise Multi-Currency Parser
 * Preserves both original currency/amount and MYR equivalent.
 */
export const wiseParser: ProviderParser = {
  provider: 'WISE',

  parse(input: ParserInput): ParsedTransaction | null {
    const combined = [input.title, input.subject, input.body]
      .filter(Boolean)
      .join(' ')
      .replace(/\s+/g, ' ')
      .trim();

    const occurredAt = input.receivedAt ?? new Date();
    const referenceNo = extractReference(combined);

    // Optional explicit MYR equivalent in notification/email, e.g. "(MYR 55.63)" or "(RM55.63)"
    const explicitMyrMatch = combined.match(/\((?:RM|MYR)\s*([\d,]+\.\d{2})\)/i);
    const explicitMyr = explicitMyrMatch ? parseAmountString(explicitMyrMatch[1]) : undefined;

    // 1. Self Balance Top-up / Conversion => INTERNAL_TRANSFER
    const topupMatch = combined.match(
      /(?:added|converted|moved)\s+([\d,]+\.\d{2})\s*([A-Z]{3})\s+(?:to\s+your\s+([A-Z]{3})\s+balance|from\s+your)/i
    );
    if (topupMatch) {
      const amount = parseAmountString(topupMatch[1]);
      const currency = normalizeCurrency(topupMatch[2]);
      return {
        provider: 'WISE',
        direction: 'INTERNAL_TRANSFER',
        amount,
        currency,
        myrEquivalent: explicitMyr ?? convertToMyr(amount, currency),
        merchantOrCounterparty: `Wise ${currency} Balance Top-up`,
        category: 'Wallet Reload / Transfer',
        referenceNo,
        occurredAt,
        accountLabel: `Wise ${currency}`,
        confidence: 0.94,
        parserUsed: 'wise_regex_topup',
      };
    }

    // 2. Incoming Money Received ("You received 1,250.00 USD from ACME CORP")
    const receivedMatch = combined.match(
      /(?:received)\s+(?:([A-Z]{3}|RM|€|£|\$)\s*)?([\d,]+\.\d{2})\s*([A-Z]{3})?(?:\s+from\s+(.+?))?(?:\s+(?:on|ref|reference|\(|\.)|$)/i
    );
    if (receivedMatch) {
      const amount = parseAmountString(receivedMatch[2]);
      const currency = normalizeCurrency(receivedMatch[3] ?? receivedMatch[1] ?? 'MYR');
      const sender = cleanMerchant(receivedMatch[4], 'Wise Sender');
      return {
        provider: 'WISE',
        direction: 'INFLOW',
        amount,
        currency,
        myrEquivalent: explicitMyr ?? convertToMyr(amount, currency),
        merchantOrCounterparty: sender,
        category: categorizeTransaction(sender, 'INFLOW'),
        referenceNo,
        occurredAt,
        accountLabel: `Wise ${currency}`,
        confidence: 0.95,
        parserUsed: 'wise_regex_inflow',
      };
    }

    // 3. Multi-currency Card Spend or Transfer ("You spent 12.50 USD at OPENAI", "You sent 200.00 SGD to JOHN DOE")
    const spendMatch = combined.match(
      /(?:spent|paid|sent|charged|transfer(?:red)?\s+of)\s+(?:([A-Z]{3}|RM|€|£|\$|S\$)\s*)?([\d,]+\.\d{2})\s*([A-Z]{3})?\s+(?:at|to)\s+(.+?)(?:\s+(?:\(|on|ref|reference|\.)|$)/i
    );
    if (spendMatch) {
      const amount = parseAmountString(spendMatch[2]);
      const currency = normalizeCurrency(spendMatch[3] ?? spendMatch[1] ?? 'MYR');
      const merchant = cleanMerchant(spendMatch[4], 'Wise Merchant');
      return {
        provider: 'WISE',
        direction: 'OUTFLOW',
        amount,
        currency,
        myrEquivalent: explicitMyr ?? convertToMyr(amount, currency),
        merchantOrCounterparty: merchant,
        category: categorizeTransaction(merchant, 'OUTFLOW'),
        referenceNo,
        occurredAt,
        accountLabel: `Wise ${currency}`,
        confidence: 0.95,
        parserUsed: 'wise_regex_outflow',
      };
    }

    return null;
  },
};

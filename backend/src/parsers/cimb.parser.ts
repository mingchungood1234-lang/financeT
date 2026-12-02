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
 * CIMB Bank / CIMB OCTO Parser
 * Supports DuitNow/FPX transfers, IBG credits, and Debit/Credit card spends
 * from both CIMB OCTO Android push notifications and CIMB email alerts.
 */
export const cimbParser: ProviderParser = {
  provider: 'CIMB',

  parse(input: ParserInput): ParsedTransaction | null {
    const combined = [input.title, input.subject, input.body]
      .filter(Boolean)
      .join(' ')
      .replace(/\s+/g, ' ')
      .trim();

    const occurredAt = input.receivedAt ?? new Date();
    const referenceNo = extractReference(combined);

    // 1. Incoming IBG / DuitNow Credit => INFLOW
    const inflowMatch = combined.match(
      /(?:received|credited(?:\s+with)?|incoming(?:\s+duitnow|\s+ibg)?(?:\s+transfer)?(?:\s+of)?)\s+(?:RM|MYR)\s*([\d,]+\.\d{2})(?:\s+(?:via\s+(?:IBG|DuitNow|GIRO)\s+)?(?:from\s+(.+?))?)?(?:\s+(?:on|ref|reference|into|\.)|$)/i
    );
    if (inflowMatch && !/debited|charged|spent|paid|transferred\s+to/i.test(combined)) {
      const amount = parseAmountString(inflowMatch[1]);
      const sender = cleanMerchant(inflowMatch[2], 'CIMB Incoming Credit');
      return {
        provider: 'CIMB',
        direction: 'INFLOW',
        amount,
        currency: 'MYR',
        myrEquivalent: amount,
        merchantOrCounterparty: sender,
        category: categorizeTransaction(sender, 'INFLOW'),
        referenceNo,
        occurredAt,
        accountLabel: 'CIMB OCTO',
        confidence: 0.94,
        parserUsed: 'cimb_regex_inflow',
      };
    }

    // 2. DuitNow / FPX Outgoing Transfer => OUTFLOW
    const transferMatch = combined.match(
      /(?:duitnow(?:\s+qr)?|fpx|instant\s+transfer|transfer(?:red)?|payment)\s*(?:of\s+)?(?:RM|MYR)\s*([\d,]+\.\d{2})\s+(?:to|at|for)\s+(.+?)(?:\s+(?:was\s+successful|is\s+successful|via|on|ref|reference|\.)|$)/i
    );
    if (transferMatch) {
      const amount = parseAmountString(transferMatch[1]);
      const counterparty = cleanMerchant(transferMatch[2], 'CIMB Transfer');
      return {
        provider: 'CIMB',
        direction: 'OUTFLOW',
        amount,
        currency: 'MYR',
        myrEquivalent: amount,
        merchantOrCounterparty: counterparty,
        category: categorizeTransaction(counterparty, 'OUTFLOW'),
        referenceNo,
        occurredAt,
        accountLabel: 'CIMB OCTO',
        confidence: 0.94,
        parserUsed: 'cimb_regex_transfer',
      };
    }

    // 3. Amount-first transfer ("RM100.00 has been transferred to TOUCH N GO EWALLET")
    const amountFirstTransfer = combined.match(
      /(?:RM|MYR)\s*([\d,]+\.\d{2})\s+(?:has\s+been\s+|was\s+)?(?:transferred|paid|debited)\s+(?:to|for|at)\s+(.+?)(?:\s+(?:via|on|ref|reference|\.)|$)/i
    );
    if (amountFirstTransfer) {
      const amount = parseAmountString(amountFirstTransfer[1]);
      const counterparty = cleanMerchant(amountFirstTransfer[2], 'CIMB Outgoing Transfer');
      return {
        provider: 'CIMB',
        direction: 'OUTFLOW',
        amount,
        currency: 'MYR',
        myrEquivalent: amount,
        merchantOrCounterparty: counterparty,
        category: categorizeTransaction(counterparty, 'OUTFLOW'),
        referenceNo,
        occurredAt,
        accountLabel: 'CIMB OCTO',
        confidence: 0.93,
        parserUsed: 'cimb_regex_amount_first',
      };
    }

    // 4. Card Spend ("MYR 89.90 spent at UNIQLO MY" or "USD 19.99 charged on CIMB Card at NETFLIX")
    const cardMatch = combined.match(
      /(RM|MYR|USD|SGD|EUR|GBP|AUD)\s*([\d,]+\.\d{2})\s+(?:was\s+)?(?:spent|charged|authorized|approved)(?:\s+on\s+your\s+[^@]+?)?\s+(?:at|to)\s+(.+?)(?:\s+(?:on|ref|reference|\.)|$)/i
    );
    if (cardMatch) {
      const currency = normalizeCurrency(cardMatch[1]);
      const amount = parseAmountString(cardMatch[2]);
      const merchant = cleanMerchant(cardMatch[3], 'CIMB Card Merchant');
      return {
        provider: 'CIMB',
        direction: 'OUTFLOW',
        amount,
        currency,
        myrEquivalent: convertToMyr(amount, currency),
        merchantOrCounterparty: merchant,
        category: categorizeTransaction(merchant, 'OUTFLOW'),
        referenceNo,
        occurredAt,
        accountLabel: 'CIMB Card',
        confidence: 0.93,
        parserUsed: 'cimb_regex_card',
      };
    }

    return null;
  },
};

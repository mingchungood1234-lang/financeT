import type { ParsedTransaction } from '../types/domain.js';
import { categorizeTransaction } from '../utils/categorizer.js';
import {
  cleanMerchant,
  extractReference,
  parseAmountString,
  type ParserInput,
  type ProviderParser,
} from './types.js';

/**
 * Touch 'n Go eWallet Parser
 * Accounting Rules:
 *  - FPX / Card / Auto-Reload self-reloads => INTERNAL_TRANSFER (never inflates income)
 *  - Incoming DuitNow P2P transfers ("received RM... from ...") => INFLOW
 *  - QR merchant payments / RFID tolls / Bill payments => OUTFLOW
 */
export const tngParser: ProviderParser = {
  provider: 'TNG',

  parse(input: ParserInput): ParsedTransaction | null {
    const combined = [input.title, input.subject, input.body]
      .filter(Boolean)
      .join(' ')
      .replace(/\s+/g, ' ')
      .trim();

    const occurredAt = input.receivedAt ?? new Date();
    const referenceNo = extractReference(combined);

    // 1. Self-Reload (FPX / Card / Auto-Reload / DuitNow Top-up from own bank) => INTERNAL_TRANSFER
    const reloadMatch = combined.match(
      /(?:auto[- ]?reload|reloaded|reload(?:\s+successful)?|top[- ]?up(?:\s+successful)?)\s+(?:of\s+)?(?:RM|MYR)\s*([\d,]+\.\d{2})/i
    );
    if (reloadMatch) {
      const amount = parseAmountString(reloadMatch[1]);
      const sourceMatch = combined.match(/(?:via|using|from)\s+([A-Za-z0-9\s'&.-]{2,45})/i);
      const merchant = cleanMerchant(sourceMatch?.[1], 'TNG eWallet Reload');
      return {
        provider: 'TNG',
        direction: 'INTERNAL_TRANSFER',
        amount,
        currency: 'MYR',
        myrEquivalent: amount,
        merchantOrCounterparty: `Reload via ${merchant}`,
        category: 'Wallet Reload / Transfer',
        referenceNo,
        occurredAt,
        accountLabel: 'TNG eWallet',
        confidence: 0.96,
        parserUsed: 'tng_regex_reload',
      };
    }

    // 2. Incoming DuitNow P2P / Money Received => INFLOW
    const receivedMatch = combined.match(
      /(?:received|credited)\s+(?:RM|MYR)\s*([\d,]+\.\d{2})(?:\s+from\s+(.+?))?(?:\s+(?:via|on|ref|reference|\.)|$)/i
    );
    if (receivedMatch) {
      const amount = parseAmountString(receivedMatch[1]);
      const senderName = cleanMerchant(receivedMatch[2], 'DuitNow P2P Sender');
      const direction = /cashback|refund|reward/i.test(combined) ? 'INFLOW' : 'INFLOW';
      return {
        provider: 'TNG',
        direction,
        amount,
        currency: 'MYR',
        myrEquivalent: amount,
        merchantOrCounterparty: senderName,
        category: categorizeTransaction(senderName, direction),
        referenceNo,
        occurredAt,
        accountLabel: 'TNG eWallet',
        confidence: 0.94,
        parserUsed: 'tng_regex_inflow',
      };
    }

    // 3. QR Merchant Payment / Transfer / RFID Toll / Bill Payment => OUTFLOW
    const paymentMatch = combined.match(
      /(?:paid|payment\s+of|spent|deducted|transferred|sent)\s+(?:RM|MYR)\s*([\d,]+\.\d{2})\s+(?:to|at|for)\s+(.+?)(?:\s+(?:via|using|on|ref|reference|with|\.)|$)/i
    );
    if (paymentMatch) {
      const amount = parseAmountString(paymentMatch[1]);
      const merchant = cleanMerchant(paymentMatch[2], 'TNG Merchant');
      return {
        provider: 'TNG',
        direction: 'OUTFLOW',
        amount,
        currency: 'MYR',
        myrEquivalent: amount,
        merchantOrCounterparty: merchant,
        category: categorizeTransaction(merchant, 'OUTFLOW'),
        referenceNo,
        occurredAt,
        accountLabel: 'TNG eWallet',
        confidence: 0.95,
        parserUsed: 'tng_regex_outflow',
      };
    }

    // 4. RFID / Toll deduction variant ("RM3.40 was deducted for PLUS RFID Toll...")
    const rfidMatch = combined.match(
      /(?:RM|MYR)\s*([\d,]+\.\d{2})\s+(?:was\s+)?(?:deducted|charged|paid)\s+(?:for|at|to)\s+(.+?)(?:\s+(?:on|ref|\.)|$)/i
    );
    if (rfidMatch) {
      const amount = parseAmountString(rfidMatch[1]);
      const merchant = cleanMerchant(rfidMatch[2], 'TNG RFID Toll');
      return {
        provider: 'TNG',
        direction: 'OUTFLOW',
        amount,
        currency: 'MYR',
        myrEquivalent: amount,
        merchantOrCounterparty: merchant,
        category: categorizeTransaction(merchant, 'OUTFLOW'),
        referenceNo,
        occurredAt,
        accountLabel: 'TNG eWallet',
        confidence: 0.92,
        parserUsed: 'tng_regex_rfid',
      };
    }

    return null;
  },
};

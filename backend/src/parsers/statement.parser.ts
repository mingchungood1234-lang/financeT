import { parse as parseCsv } from 'csv-parse/sync';
import type { ParsedTransaction, Provider, TransactionDirection } from '../types/domain.js';
import { categorizeTransaction } from '../utils/categorizer.js';
import { convertToMyr, normalizeCurrency } from '../utils/fx.js';
import { cleanMerchant, parseAmountString } from './types.js';

/**
 * Parses CSV or PDF monthly statements exported from TNG eWallet, CIMB, HLB, and Wise.
 */
export async function parseStatementFile(params: {
  buffer: Buffer;
  filename: string;
  provider: Provider;
}): Promise<ParsedTransaction[]> {
  const lower = params.filename.toLowerCase();
  if (lower.endsWith('.csv')) {
    return parseCsvStatement(params.buffer.toString('utf-8'), params.provider);
  }
  if (lower.endsWith('.pdf')) {
    // Dynamic import avoids pdf-parse's debug file lookup on module load
    const pdfParseModule = await import('pdf-parse');
    const pdfParse = pdfParseModule.default ?? pdfParseModule;
    const data = await pdfParse(params.buffer);
    return parseStatementText(data.text, params.provider);
  }
  // Plain text fallback (useful for OCR'd iOS Share Sheet receipts)
  return parseStatementText(params.buffer.toString('utf-8'), params.provider);
}

export function parseCsvStatement(csvContent: string, provider: Provider): ParsedTransaction[] {
  const records = parseCsv(csvContent, {
    columns: true,
    skip_empty_lines: true,
    trim: true,
    relax_column_count: true,
  }) as Record<string, string>[];

  const results: ParsedTransaction[] = [];

  for (const row of records) {
    const normalized: Record<string, string> = {};
    for (const [k, v] of Object.entries(row)) {
      normalized[k.toLowerCase().trim()] = v?.trim() ?? '';
    }

    const dateStr =
      normalized['date'] ||
      normalized['transaction date'] ||
      normalized['created on'] ||
      normalized['posting date'] ||
      '';
    const description =
      normalized['description'] ||
      normalized['merchant'] ||
      normalized['details'] ||
      normalized['transaction details'] ||
      normalized['target name'] ||
      normalized['source name'] ||
      'Statement Entry';
    const refNo =
      normalized['reference'] ||
      normalized['reference no'] ||
      normalized['transaction id'] ||
      normalized['transferwise id'] ||
      null;
    const currency = normalizeCurrency(
      normalized['currency'] || normalized['source currency'] || 'MYR'
    );

    const debitRaw = normalized['debit'] || normalized['withdrawal'] || normalized['money out'] || '';
    const creditRaw = normalized['credit'] || normalized['deposit'] || normalized['money in'] || '';
    const amountRaw = normalized['amount'] || normalized['source amount'] || '';

    let amount = 0;
    let direction: TransactionDirection = 'OUTFLOW';

    if (debitRaw && parseAmountString(debitRaw) > 0) {
      amount = parseAmountString(debitRaw);
      direction = 'OUTFLOW';
    } else if (creditRaw && parseAmountString(creditRaw) > 0) {
      amount = parseAmountString(creditRaw);
      direction = 'INFLOW';
    } else if (amountRaw) {
      const signed = Number.parseFloat(amountRaw.replace(/[^0-9.-]/g, ''));
      if (!Number.isFinite(signed) || signed === 0) continue;
      amount = Math.abs(signed);
      direction = signed < 0 ? 'OUTFLOW' : 'INFLOW';
    } else {
      continue;
    }

    // Apply TNG self-reload rule
    if (provider === 'TNG' && /reload|top[- ]?up|fpx/i.test(description)) {
      direction = 'INTERNAL_TRANSFER';
    }

    const parsedDate = parseFlexibleDate(dateStr);
    const merchant = cleanMerchant(description, `${provider} Statement Entry`);

    results.push({
      provider,
      direction,
      amount,
      currency,
      myrEquivalent: convertToMyr(amount, currency),
      merchantOrCounterparty: merchant,
      category: categorizeTransaction(merchant, direction),
      referenceNo: refNo || null,
      occurredAt: parsedDate,
      accountLabel: `${provider} Statement`,
      confidence: 0.9,
      parserUsed: `${provider.toLowerCase()}_csv_statement`,
    });
  }

  return results;
}

/**
 * Parses extracted text lines from HLB, CIMB, TNG, or Wise monthly PDF statements.
 * Matches standard Malaysian bank statement rows like:
 *   "15/11/2026 DUITNOW QR ORIENTAL KOPI -18.90"
 *   "2026-11-16 09:42:00 Reload via FPX CIMB +100.00"
 *   "18 Nov 2026 JAYA GROCER KLCC DR 68.50"
 */
export function parseStatementText(text: string, provider: Provider): ParsedTransaction[] {
  const lines = text.split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
  const results: ParsedTransaction[] = [];

  const lineRegex =
    /^(\d{2}[/-]\d{2}[/-]\d{2,4}|\d{4}-\d{2}-\d{2}|\d{1,2}\s+[A-Za-z]{3}\s+\d{4})(?:\s+\d{2}:\d{2}(?::\d{2})?)?\s+(.+?)\s+(DR|CR|[+-])?\s*(?:RM|MYR|USD|SGD|EUR|GBP)?\s*([\d,]+\.\d{2})\s*(DR|CR)?$/i;

  for (const line of lines) {
    const match = line.match(lineRegex);
    if (!match) continue;

    const [, rawDate, rawDesc, prefixSign, rawAmt, suffixSign] = match;
    const amount = parseAmountString(rawAmt);
    if (amount <= 0) continue;

    const sign = (prefixSign || suffixSign || '').toUpperCase();
    let direction: TransactionDirection = 'OUTFLOW';
    if (sign === '+' || sign === 'CR' || /\b(credit|received|ibg|salary|refund)\b/i.test(rawDesc)) {
      direction = 'INFLOW';
    }
    if (provider === 'TNG' && /\b(reload|top[- ]?up|fpx)\b/i.test(rawDesc)) {
      direction = 'INTERNAL_TRANSFER';
    }

    const merchant = cleanMerchant(rawDesc, `${provider} PDF Entry`);
    const occurredAt = parseFlexibleDate(rawDate);

    results.push({
      provider,
      direction,
      amount,
      currency: 'MYR',
      myrEquivalent: amount,
      merchantOrCounterparty: merchant,
      category: categorizeTransaction(merchant, direction),
      referenceNo: null,
      occurredAt,
      accountLabel: `${provider} Statement`,
      confidence: 0.85,
      parserUsed: `${provider.toLowerCase()}_pdf_statement`,
    });
  }

  return results;
}

export function parseFlexibleDate(raw: string): Date {
  const trimmed = raw.trim();
  // DD/MM/YYYY or DD-MM-YYYY
  const dmy = trimmed.match(/^(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})$/);
  if (dmy) {
    const day = Number.parseInt(dmy[1], 10);
    const month = Number.parseInt(dmy[2], 10) - 1;
    let year = Number.parseInt(dmy[3], 10);
    if (year < 100) year += 2000;
    return new Date(Date.UTC(year, month, day, 12, 0, 0));
  }
  const parsed = new Date(trimmed);
  return Number.isNaN(parsed.getTime()) ? new Date() : parsed;
}

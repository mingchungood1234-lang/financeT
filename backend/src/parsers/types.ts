import type { ParsedTransaction, Provider } from '../types/domain.js';

export interface ParserInput {
  title?: string;
  body: string;
  subject?: string;
  sender?: string;
  receivedAt?: Date;
}

export interface ProviderParser {
  provider: Provider;
  parse(input: ParserInput): ParsedTransaction | null;
}

export function parseAmountString(raw: string): number {
  const cleaned = raw.replace(/,/g, '').trim();
  const value = Number.parseFloat(cleaned);
  return Number.isFinite(value) ? value : 0;
}

export function extractReference(text: string): string | null {
  const patterns = [
    /(?:ref(?:erence)?(?:\s*no\.?|\s*id)?|txn\s*id|transaction\s*id|receipt\s*no\.?)\s*[:#-]?\s*([A-Z0-9_-]{5,32})/i,
    /\b((?:TNG|DN|FPX|IBG|HLB|CIMB|WISE)[A-Z0-9]{6,24})\b/i,
  ];
  for (const pattern of patterns) {
    const match = text.match(pattern);
    if (match?.[1]) return match[1].trim();
  }
  return null;
}

export function cleanMerchant(raw: string | undefined | null, fallback: string): string {
  if (!raw) return fallback;
  const cleaned = raw
    .replace(/\s+(?:on|at|via|with|ref|reference|txn|transaction|using|from\s+your)\b.*$/i, '')
    .replace(/[.,;:\-!]+$/, '')
    .replace(/\s+/g, ' ')
    .trim();
  return cleaned.length > 1 ? cleaned : fallback;
}

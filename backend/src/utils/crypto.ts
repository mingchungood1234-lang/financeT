import crypto from 'node:crypto';
import type { Provider, TransactionDirection } from '../types/domain.js';

export function generateApiKey(): string {
  return `ft_live_${crypto.randomBytes(24).toString('hex')}`;
}

export function hashApiKey(apiKey: string): string {
  return crypto.createHash('sha256').update(apiKey).digest('hex');
}

export function generateInboundAlias(domain: string): string {
  const token = crypto.randomBytes(4).toString('hex');
  return `u_${token}@${domain}`;
}

export function normalizeIdentifier(input: string | null | undefined): string {
  if (!input) return 'unknown';
  return input
    .toLowerCase()
    .replace(/[^a-z0-9]/g, '')
    .trim()
    .slice(0, 40) || 'unknown';
}

export function computeFiveMinuteBucket(date: Date): number {
  const FIVE_MIN_MS = 5 * 60 * 1000;
  return Math.floor(date.getTime() / FIVE_MIN_MS);
}

/**
 * Deterministic fingerprint hash so capturing the same event via
 * Android Push + Email + Monthly PDF Statement never creates duplicates.
 */
export function buildFingerprintHash(params: {
  userId: string;
  provider: Provider;
  direction: TransactionDirection;
  amount: number;
  occurredAt: Date;
  referenceNo?: string | null;
  merchantOrCounterparty: string;
}): string {
  const bucket = computeFiveMinuteBucket(params.occurredAt);
  const normalizedAmount = Number(params.amount).toFixed(2);
  const identifier = params.referenceNo
    ? `ref:${normalizeIdentifier(params.referenceNo)}`
    : `mer:${normalizeIdentifier(params.merchantOrCounterparty)}`;

  const canonical = [
    params.userId,
    params.provider,
    params.direction,
    normalizedAmount,
    String(bucket),
    identifier,
  ].join('|');

  return crypto.createHash('sha256').update(canonical).digest('hex');
}

import type { Provider, TransactionDirection } from '../types/domain.js';
import { buildFingerprintHash } from '../utils/crypto.js';

export const TRANSFER_PAIR_WINDOW_MS = 5 * 60 * 1000;

export interface CandidateTransaction {
  id: string;
  userId: string;
  provider: Provider;
  direction: TransactionDirection;
  amount: number;
  currency: string;
  myrEquivalent: number;
  merchantOrCounterparty: string;
  occurredAt: Date;
  pairedTransactionId?: string | null;
}

export function computeTransactionFingerprint(params: {
  userId: string;
  provider: Provider;
  direction: TransactionDirection;
  amount: number;
  occurredAt: Date;
  referenceNo?: string | null;
  merchantOrCounterparty: string;
}): string {
  return buildFingerprintHash(params);
}

/**
 * Pure transfer-pairing detector so it can be unit-tested independently of the DB.
 * Pairs an OUTFLOW from a bank (e.g., CIMB/HLB -RM100.00) with a matching
 * INFLOW or INTERNAL_TRANSFER reload in a wallet/other account (e.g., TNG +RM100.00)
 * within a 5-minute window and matching MYR amount (within RM 0.01 tolerance).
 */
export function findTransferPairCandidate(
  incoming: {
    userId: string;
    provider: Provider;
    direction: TransactionDirection;
    amount: number;
    currency: string;
    myrEquivalent: number;
    occurredAt: Date;
  },
  recentTransactions: CandidateTransaction[]
): CandidateTransaction | null {
  const incomingTime = incoming.occurredAt.getTime();

  for (const existing of recentTransactions) {
    if (existing.userId !== incoming.userId) continue;
    if (existing.provider === incoming.provider) continue;
    if (existing.pairedTransactionId) continue;

    const timeDiff = Math.abs(existing.occurredAt.getTime() - incomingTime);
    if (timeDiff > TRANSFER_PAIR_WINDOW_MS) continue;

    const amountDiff = Math.abs(existing.myrEquivalent - incoming.myrEquivalent);
    if (amountDiff > 0.01) continue;

    const isOutflowToReloadOrInflow =
      (incoming.direction === 'OUTFLOW' &&
        (existing.direction === 'INFLOW' || existing.direction === 'INTERNAL_TRANSFER')) ||
      ((incoming.direction === 'INFLOW' || incoming.direction === 'INTERNAL_TRANSFER') &&
        existing.direction === 'OUTFLOW');

    if (isOutflowToReloadOrInflow) {
      return existing;
    }
  }

  return null;
}

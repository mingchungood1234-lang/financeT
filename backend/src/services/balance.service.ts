import { Prisma } from '@prisma/client';
import { prisma } from '../db/prisma.js';
import type { TransactionDirection } from '../types/domain.js';

export interface BalanceEntry {
  direction: TransactionDirection;
  myrEquivalent: number;
  rawPayload?: Record<string, unknown> | null;
}

/**
 * Pure ledger-to-balance computation (used for deterministic account balance
 * recalculation on create/edit/delete and unit tests).
 *
 * Accounting convention:
 * - INFLOW: +myrEquivalent
 * - OUTFLOW: -myrEquivalent
 * - INTERNAL_TRANSFER: checks `transferLeg` in rawPayload ('CREDIT' -> +, 'DEBIT' -> -);
 *   for TNG/Wise auto-captured self-reloads without an explicit leg, defaults to +myrEquivalent.
 */
export function computeSignedDelta(entry: BalanceEntry): number {
  const amt = Math.abs(entry.myrEquivalent);
  if (entry.direction === 'INFLOW') return amt;
  if (entry.direction === 'OUTFLOW') return -amt;

  const leg = (entry.rawPayload?.transferLeg as string | undefined)?.toUpperCase();
  if (leg === 'DEBIT') return -amt;
  if (leg === 'CREDIT') return amt;

  // Auto-paired bank debit vs wallet reload
  const originalDirection = (entry.rawPayload?.originalDirection as string | undefined)?.toUpperCase();
  if (originalDirection === 'OUTFLOW') return -amt;
  return amt;
}

export function computeBalanceFromEntries(entries: BalanceEntry[]): number {
  const total = entries.reduce((sum, entry) => sum + computeSignedDelta(entry), 0);
  return Number(total.toFixed(4));
}

export interface BudgetUtilization {
  category: string;
  monthlyLimit: number;
  spent: number;
  remaining: number;
  percentUsed: number;
  status: 'ON_TRACK' | 'NEAR_LIMIT' | 'OVER_BUDGET';
}

export function computeBudgetUtilization(
  category: string,
  monthlyLimit: number,
  spent: number
): BudgetUtilization {
  const safeLimit = Math.max(0, monthlyLimit);
  const safeSpent = Math.max(0, spent);
  const remaining = Number((safeLimit - safeSpent).toFixed(2));
  const percentUsed =
    safeLimit > 0 ? Number(((safeSpent / safeLimit) * 100).toFixed(1)) : 0;

  let status: BudgetUtilization['status'] = 'ON_TRACK';
  if (safeSpent > safeLimit && safeLimit > 0) {
    status = 'OVER_BUDGET';
  } else if (percentUsed >= 80) {
    status = 'NEAR_LIMIT';
  }

  return {
    category,
    monthlyLimit: Number(safeLimit.toFixed(2)),
    spent: Number(safeSpent.toFixed(2)),
    remaining,
    percentUsed,
    status,
  };
}

/**
 * Recomputes an account's `current_balance` directly from its ledger transactions
 * so manual creates, edits, deletions, and automated captures can never drift.
 */
export async function recalculateAccountBalance(
  accountId: string,
  txClient: Prisma.TransactionClient | typeof prisma = prisma
): Promise<number> {
  const rows = await txClient.transaction.findMany({
    where: { accountId },
    select: {
      direction: true,
      myrEquivalent: true,
      rawPayload: true,
    },
  });

  const balance = computeBalanceFromEntries(
    rows.map((r) => ({
      direction: r.direction,
      myrEquivalent: Number(r.myrEquivalent),
      rawPayload: (r.rawPayload as Record<string, unknown> | null) ?? null,
    }))
  );

  await txClient.account.update({
    where: { id: accountId },
    data: {
      currentBalance: new Prisma.Decimal(balance.toFixed(4)),
      lastSyncedAt: new Date(),
    },
  });

  return balance;
}

import { describe, expect, it } from 'vitest';
import {
  computeBalanceFromEntries,
  computeBudgetUtilization,
  computeSignedDelta,
} from '../services/balance.service.js';

describe('Account Balance Recalculation Engine', () => {
  it('computes accurate balance across inflows, outflows, and paired transfers', () => {
    const balance = computeBalanceFromEntries([
      { direction: 'INFLOW', myrEquivalent: 5800 },
      { direction: 'OUTFLOW', myrEquivalent: 68.5 },
      { direction: 'OUTFLOW', myrEquivalent: 14.5 },
      // Bank debit leg of a paired RM100 TNG reload
      {
        direction: 'INTERNAL_TRANSFER',
        myrEquivalent: 100,
        rawPayload: { transferLeg: 'DEBIT' },
      },
    ]);

    expect(balance).toBe(5617);
  });

  it('credits TNG wallet balance for self-reloads and credits', () => {
    const tngBalance = computeBalanceFromEntries([
      {
        direction: 'INTERNAL_TRANSFER',
        myrEquivalent: 100,
        rawPayload: { transferLeg: 'CREDIT' },
      },
      { direction: 'OUTFLOW', myrEquivalent: 14.5 },
      { direction: 'INFLOW', myrEquivalent: 45 },
    ]);

    expect(tngBalance).toBe(130.5);
  });

  it('respects originalDirection for auto-paired bank outflows', () => {
    expect(
      computeSignedDelta({
        direction: 'INTERNAL_TRANSFER',
        myrEquivalent: 200,
        rawPayload: { originalDirection: 'OUTFLOW' },
      })
    ).toBe(-200);
  });
});

describe('Monthly Category Budget Utilization', () => {
  it('classifies ON_TRACK, NEAR_LIMIT, and OVER_BUDGET accurately', () => {
    expect(computeBudgetUtilization('Food & Dining', 800, 400)).toMatchObject({
      remaining: 400,
      percentUsed: 50,
      status: 'ON_TRACK',
    });

    expect(computeBudgetUtilization('Groceries', 500, 425)).toMatchObject({
      remaining: 75,
      percentUsed: 85,
      status: 'NEAR_LIMIT',
    });

    expect(computeBudgetUtilization('Shopping', 300, 360)).toMatchObject({
      remaining: -60,
      percentUsed: 120,
      status: 'OVER_BUDGET',
    });
  });
});

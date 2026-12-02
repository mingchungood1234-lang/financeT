import { describe, expect, it } from 'vitest';
import {
  computeTransactionFingerprint,
  findTransferPairCandidate,
} from '../services/deduplication.service.js';

describe('Deduplication & Transfer Pairing Engine', () => {
  it('produces identical fingerprint hash for Android Push and Email within the same 5-minute bucket', () => {
    const pushHash = computeTransactionFingerprint({
      userId: 'user-123',
      provider: 'TNG',
      direction: 'OUTFLOW',
      amount: 14.5,
      occurredAt: new Date('2026-11-15T08:31:05Z'),
      referenceNo: 'TNG-2026-0091',
      merchantOrCounterparty: 'ZUS COFFEE KLCC',
    });

    const emailHash = computeTransactionFingerprint({
      userId: 'user-123',
      provider: 'TNG',
      direction: 'OUTFLOW',
      amount: 14.5,
      occurredAt: new Date('2026-11-15T08:33:40Z'),
      referenceNo: 'tng20260091',
      merchantOrCounterparty: 'Zus Coffee',
    });

    expect(pushHash).toBe(emailHash);
  });

  it('pairs CIMB -RM100.00 OUTFLOW with TNG +RM100.00 Reload within 5 minutes as INTERNAL_TRANSFER', () => {
    const cimbOutflow = {
      id: 'tx-cimb-1',
      userId: 'user-123',
      provider: 'CIMB' as const,
      direction: 'OUTFLOW' as const,
      amount: 100,
      currency: 'MYR',
      myrEquivalent: 100,
      merchantOrCounterparty: 'TOUCH N GO EWALLET',
      occurredAt: new Date('2026-11-15T09:00:00Z'),
      pairedTransactionId: null,
    };

    const incomingTngReload = {
      userId: 'user-123',
      provider: 'TNG' as const,
      direction: 'INTERNAL_TRANSFER' as const,
      amount: 100,
      currency: 'MYR',
      myrEquivalent: 100,
      occurredAt: new Date('2026-11-15T09:02:15Z'),
    };

    const match = findTransferPairCandidate(incomingTngReload, [cimbOutflow]);
    expect(match).not.toBeNull();
    expect(match?.id).toBe('tx-cimb-1');
  });

  it('does NOT pair transactions separated by more than 5 minutes', () => {
    const cimbOutflow = {
      id: 'tx-cimb-2',
      userId: 'user-123',
      provider: 'CIMB' as const,
      direction: 'OUTFLOW' as const,
      amount: 100,
      currency: 'MYR',
      myrEquivalent: 100,
      merchantOrCounterparty: 'TOUCH N GO EWALLET',
      occurredAt: new Date('2026-11-15T09:00:00Z'),
      pairedTransactionId: null,
    };

    const lateTngReload = {
      userId: 'user-123',
      provider: 'TNG' as const,
      direction: 'INTERNAL_TRANSFER' as const,
      amount: 100,
      currency: 'MYR',
      myrEquivalent: 100,
      occurredAt: new Date('2026-11-15T09:08:00Z'),
    };

    const match = findTransferPairCandidate(lateTngReload, [cimbOutflow]);
    expect(match).toBeNull();
  });
});

import { Prisma } from '@prisma/client';
import { prisma } from '../db/prisma.js';
import type { IngestContext, ParsedTransaction } from '../types/domain.js';
import { categorizeTransaction } from '../utils/categorizer.js';
import { convertToMyr, normalizeCurrency } from '../utils/fx.js';
import { recalculateAccountBalance } from './balance.service.js';
import {
  computeTransactionFingerprint,
  findTransferPairCandidate,
  TRANSFER_PAIR_WINDOW_MS,
} from './deduplication.service.js';

export interface IngestResult {
  status: 'CREATED' | 'DUPLICATE' | 'PAIRED_INTERNAL_TRANSFER';
  transactionId?: string;
  pairedWithId?: string;
  fingerprintHash: string;
}

export async function ingestParsedTransaction(
  parsed: ParsedTransaction,
  ctx: IngestContext
): Promise<IngestResult> {
  const currency = normalizeCurrency(parsed.currency);
  const myrEquivalent = parsed.myrEquivalent ?? convertToMyr(parsed.amount, currency);
  const fingerprintHash = computeTransactionFingerprint({
    userId: ctx.userId,
    provider: parsed.provider,
    direction: parsed.direction,
    amount: parsed.amount,
    occurredAt: parsed.occurredAt,
    referenceNo: parsed.referenceNo,
    merchantOrCounterparty: parsed.merchantOrCounterparty,
  });

  // 1. Check exact fingerprint deduplication
  const existingDuplicate = await prisma.transaction.findUnique({
    where: { fingerprintHash },
    select: { id: true },
  });

  if (existingDuplicate) {
    return {
      status: 'DUPLICATE',
      transactionId: existingDuplicate.id,
      fingerprintHash,
    };
  }

  // 2. Ensure account exists for (userId, provider, accountLabel)
  const accountLabel = parsed.accountLabel ?? `${parsed.provider} Account`;
  const account = await prisma.account.upsert({
    where: {
      userId_provider_accountLabel: {
        userId: ctx.userId,
        provider: parsed.provider,
        accountLabel,
      },
    },
    update: {
      lastSyncedAt: new Date(),
    },
    create: {
      userId: ctx.userId,
      provider: parsed.provider,
      accountLabel,
      currency,
      lastSyncedAt: new Date(),
    },
  });

  // 3. Look for a 5-minute window transfer pair across other providers
  const windowStart = new Date(parsed.occurredAt.getTime() - TRANSFER_PAIR_WINDOW_MS);
  const windowEnd = new Date(parsed.occurredAt.getTime() + TRANSFER_PAIR_WINDOW_MS);

  const recentCandidates = await prisma.transaction.findMany({
    where: {
      userId: ctx.userId,
      provider: { not: parsed.provider },
      pairedTransactionId: null,
      occurredAt: {
        gte: windowStart,
        lte: windowEnd,
      },
    },
  });

  const pairMatch = findTransferPairCandidate(
    {
      userId: ctx.userId,
      provider: parsed.provider,
      direction: parsed.direction,
      amount: parsed.amount,
      currency,
      myrEquivalent,
      occurredAt: parsed.occurredAt,
    },
    recentCandidates.map((t) => ({
      id: t.id,
      userId: t.userId,
      provider: t.provider,
      direction: t.direction,
      amount: Number(t.amount),
      currency: t.currency,
      myrEquivalent: Number(t.myrEquivalent),
      merchantOrCounterparty: t.merchantOrCounterparty,
      occurredAt: t.occurredAt,
      pairedTransactionId: t.pairedTransactionId,
    }))
  );

  const effectiveDirection = pairMatch ? 'INTERNAL_TRANSFER' : parsed.direction;
  const effectiveCategory = pairMatch
    ? 'Wallet Reload / Transfer'
    : (parsed.category ?? categorizeTransaction(parsed.merchantOrCounterparty, effectiveDirection));

  const enrichedPayload: Record<string, unknown> = {
    ...ctx.rawPayload,
    originalDirection: parsed.direction,
    ...(pairMatch
      ? { transferLeg: parsed.direction === 'OUTFLOW' ? 'DEBIT' : 'CREDIT' }
      : {}),
  };

  const created = await prisma.$transaction(async (tx) => {
    const newTx = await tx.transaction.create({
      data: {
        userId: ctx.userId,
        accountId: account.id,
        provider: parsed.provider,
        direction: effectiveDirection,
        amount: new Prisma.Decimal(parsed.amount.toFixed(4)),
        currency,
        myrEquivalent: new Prisma.Decimal(myrEquivalent.toFixed(4)),
        merchantOrCounterparty: parsed.merchantOrCounterparty,
        category: effectiveCategory,
        referenceNo: parsed.referenceNo ?? null,
        sourceChannel: ctx.sourceChannel,
        fingerprintHash,
        pairedTransactionId: pairMatch?.id ?? null,
        rawPayload: enrichedPayload as Prisma.InputJsonValue,
        occurredAt: parsed.occurredAt,
      },
    });

    if (pairMatch) {
      const counterpart = await tx.transaction.findUnique({ where: { id: pairMatch.id } });
      if (counterpart) {
        const counterpartPayload = {
          ...((counterpart.rawPayload as Record<string, unknown>) ?? {}),
          originalDirection: counterpart.direction,
          transferLeg: counterpart.direction === 'OUTFLOW' ? 'DEBIT' : 'CREDIT',
        };
        await tx.transaction.update({
          where: { id: pairMatch.id },
          data: {
            direction: 'INTERNAL_TRANSFER',
            category: 'Wallet Reload / Transfer',
            pairedTransactionId: newTx.id,
            rawPayload: counterpartPayload as Prisma.InputJsonValue,
          },
        });
        await recalculateAccountBalance(counterpart.accountId, tx);
      }
    }

    await recalculateAccountBalance(account.id, tx);
    return newTx;
  });

  if (pairMatch) {
    return {
      status: 'PAIRED_INTERNAL_TRANSFER',
      transactionId: created.id,
      pairedWithId: pairMatch.id,
      fingerprintHash,
    };
  }

  return {
    status: 'CREATED',
    transactionId: created.id,
    fingerprintHash,
  };
}

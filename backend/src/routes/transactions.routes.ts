import crypto from 'node:crypto';
import { Prisma } from '@prisma/client';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { prisma } from '../db/prisma.js';
import { requireApiKey } from '../middleware/auth.js';
import { getMonthlySummary } from '../services/analytics.service.js';
import { recalculateAccountBalance } from '../services/balance.service.js';
import { categorizeTransaction } from '../utils/categorizer.js';
import { convertToMyr, normalizeCurrency } from '../utils/fx.js';

const providerEnum = z.enum(['TNG', 'CIMB', 'WISE', 'HLB', 'CASH']);
const directionEnum = z.enum(['INFLOW', 'OUTFLOW', 'INTERNAL_TRANSFER']);

const listQuerySchema = z.object({
  provider: providerEnum.optional(),
  direction: directionEnum.optional(),
  category: z.string().optional(),
  uncategorizedOnly: z
    .enum(['true', 'false'])
    .optional()
    .transform((v) => v === 'true'),
  search: z.string().optional(),
  month: z.string().regex(/^\d{4}-\d{2}$/).optional(),
  limit: z.coerce.number().int().min(1).max(200).default(50),
  offset: z.coerce.number().int().min(0).default(0),
});

const createManualTransactionSchema = z.object({
  provider: providerEnum,
  toProvider: providerEnum.optional(), // Optional destination account for manual INTERNAL_TRANSFER
  direction: directionEnum,
  amount: z.coerce.number().positive(),
  currency: z.string().min(2).max(5).default('MYR'),
  merchantOrCounterparty: z.string().min(1).max(120),
  category: z.string().min(1).max(60).optional(),
  referenceNo: z.string().max(64).nullable().optional(),
  occurredAt: z.string().datetime().optional(),
});

const patchTransactionSchema = z.object({
  provider: providerEnum.optional(),
  direction: directionEnum.optional(),
  amount: z.coerce.number().positive().optional(),
  currency: z.string().min(2).max(5).optional(),
  category: z.string().min(1).max(60).optional(),
  merchantOrCounterparty: z.string().min(1).max(120).optional(),
  referenceNo: z.string().max(64).nullable().optional(),
  occurredAt: z.string().datetime().optional(),
});

function serializeTransaction(t: {
  id: string;
  provider: string;
  direction: string;
  amount: Prisma.Decimal;
  currency: string;
  myrEquivalent: Prisma.Decimal;
  merchantOrCounterparty: string;
  category: string;
  referenceNo: string | null;
  sourceChannel: string;
  pairedTransactionId: string | null;
  occurredAt: Date;
}) {
  return {
    id: t.id,
    provider: t.provider,
    direction: t.direction,
    amount: Number(t.amount),
    currency: t.currency,
    myrEquivalent: Number(t.myrEquivalent),
    merchantOrCounterparty: t.merchantOrCounterparty,
    category: t.category,
    referenceNo: t.referenceNo,
    sourceChannel: t.sourceChannel,
    pairedTransactionId: t.pairedTransactionId,
    occurredAt: t.occurredAt.toISOString(),
  };
}

export async function transactionsRoutes(app: FastifyInstance): Promise<void> {
  // List transactions with provider, search, month, and Uncategorized Review filters
  app.get(
    '/api/v1/transactions',
    { preHandler: requireApiKey },
    async (request, reply) => {
      const parsed = listQuerySchema.safeParse(request.query);
      if (!parsed.success) {
        return reply
          .code(400)
          .send({ error: 'Invalid query params', details: parsed.error.flatten() });
      }

      const q = parsed.data;
      const where: Record<string, unknown> = {
        userId: request.authUser!.id,
      };

      if (q.provider) where.provider = q.provider;
      if (q.direction) where.direction = q.direction;
      if (q.uncategorizedOnly) {
        where.category = 'Uncategorized';
        where.direction = { not: 'INTERNAL_TRANSFER' };
      } else if (q.category) {
        where.category = q.category;
      }

      if (q.search) {
        where.OR = [
          { merchantOrCounterparty: { contains: q.search, mode: 'insensitive' } },
          { category: { contains: q.category ?? q.search, mode: 'insensitive' } },
          { referenceNo: { contains: q.search, mode: 'insensitive' } },
        ];
      }

      if (q.month) {
        const [y, m] = q.month.split('-').map(Number);
        where.occurredAt = {
          gte: new Date(Date.UTC(y, m - 1, 1)),
          lt: new Date(Date.UTC(y, m, 1)),
        };
      }

      const [items, total] = await Promise.all([
        prisma.transaction.findMany({
          where,
          orderBy: { occurredAt: 'desc' },
          take: q.limit,
          skip: q.offset,
        }),
        prisma.transaction.count({ where }),
      ]);

      return reply.code(200).send({
        total,
        items: items.map(serializeTransaction),
      });
    }
  );

  // Manual Quick-Add (Expense | Income | Transfer) with automatic account balance recalculation
  app.post(
    '/api/v1/transactions',
    { preHandler: requireApiKey },
    async (request, reply) => {
      const parsed = createManualTransactionSchema.safeParse(request.body);
      if (!parsed.success) {
        return reply
          .code(400)
          .send({ error: 'Invalid transaction payload', details: parsed.error.flatten() });
      }

      const userId = request.authUser!.id;
      const data = parsed.data;
      const currency = normalizeCurrency(data.currency);
      const myrEquivalent = convertToMyr(data.amount, currency);
      const occurredAt = data.occurredAt ? new Date(data.occurredAt) : new Date();
      const category =
        data.category ?? categorizeTransaction(data.merchantOrCounterparty, data.direction);

      const created = await prisma.$transaction(async (tx) => {
        const accountLabel = `${data.provider} Account`;
        const sourceAccount = await tx.account.upsert({
          where: {
            userId_provider_accountLabel: {
              userId,
              provider: data.provider,
              accountLabel,
            },
          },
          update: { lastSyncedAt: new Date() },
          create: {
            userId,
            provider: data.provider,
            accountLabel,
            currency,
            lastSyncedAt: new Date(),
          },
        });

        const manualHash = crypto
          .createHash('sha256')
          .update(`manual|${userId}|${Date.now()}|${crypto.randomUUID()}`)
          .digest('hex');

        const primary = await tx.transaction.create({
          data: {
            userId,
            accountId: sourceAccount.id,
            provider: data.provider,
            direction: data.direction,
            amount: new Prisma.Decimal(data.amount.toFixed(4)),
            currency,
            myrEquivalent: new Prisma.Decimal(myrEquivalent.toFixed(4)),
            merchantOrCounterparty: data.merchantOrCounterparty,
            category:
              data.direction === 'INTERNAL_TRANSFER' ? 'Wallet Reload / Transfer' : category,
            referenceNo: data.referenceNo ?? null,
            sourceChannel: 'MANUAL',
            fingerprintHash: manualHash,
            rawPayload: {
              source: 'MANUAL_QUICK_ADD',
              ...(data.direction === 'INTERNAL_TRANSFER' ? { transferLeg: 'DEBIT' } : {}),
            },
            occurredAt,
          },
        });

        // If user created a Transfer between two distinct providers, create paired CREDIT leg
        if (
          data.direction === 'INTERNAL_TRANSFER' &&
          data.toProvider &&
          data.toProvider !== data.provider
        ) {
          const destLabel = `${data.toProvider} Account`;
          const destAccount = await tx.account.upsert({
            where: {
              userId_provider_accountLabel: {
                userId,
                provider: data.toProvider,
                accountLabel: destLabel,
              },
            },
            update: { lastSyncedAt: new Date() },
            create: {
              userId,
              provider: data.toProvider,
              accountLabel: destLabel,
              currency,
              lastSyncedAt: new Date(),
            },
          });

          const pairHash = crypto
            .createHash('sha256')
            .update(`manual_pair|${userId}|${Date.now()}|${crypto.randomUUID()}`)
            .digest('hex');

          const counterpart = await tx.transaction.create({
            data: {
              userId,
              accountId: destAccount.id,
              provider: data.toProvider,
              direction: 'INTERNAL_TRANSFER',
              amount: new Prisma.Decimal(data.amount.toFixed(4)),
              currency,
              myrEquivalent: new Prisma.Decimal(myrEquivalent.toFixed(4)),
              merchantOrCounterparty: `Transfer from ${data.provider}`,
              category: 'Wallet Reload / Transfer',
              referenceNo: data.referenceNo ?? null,
              sourceChannel: 'MANUAL',
              fingerprintHash: pairHash,
              pairedTransactionId: primary.id,
              rawPayload: {
                source: 'MANUAL_QUICK_ADD',
                transferLeg: 'CREDIT',
              },
              occurredAt,
            },
          });

          await tx.transaction.update({
            where: { id: primary.id },
            data: { pairedTransactionId: counterpart.id },
          });

          await recalculateAccountBalance(destAccount.id, tx);
        }

        const updatedBalance = await recalculateAccountBalance(sourceAccount.id, tx);
        return { primary, updatedBalance };
      });

      return reply.code(201).send({
        transaction: serializeTransaction(created.primary),
        accountBalance: created.updatedBalance,
      });
    }
  );

  // Full Transaction Edit (amount, provider, category, merchant, direction, date) + Balance Recalc
  app.patch(
    '/api/v1/transactions/:id',
    { preHandler: requireApiKey },
    async (request, reply) => {
      const { id } = request.params as { id: string };
      const parsed = patchTransactionSchema.safeParse(request.body);
      if (!parsed.success) {
        return reply
          .code(400)
          .send({ error: 'Invalid update payload', details: parsed.error.flatten() });
      }

      const userId = request.authUser!.id;
      const existing = await prisma.transaction.findFirst({
        where: { id, userId },
      });

      if (!existing) {
        return reply.code(404).send({ error: 'Transaction not found' });
      }

      const data = parsed.data;
      const result = await prisma.$transaction(async (tx) => {
        const nextProvider = data.provider ?? existing.provider;
        const nextCurrency = normalizeCurrency(data.currency ?? existing.currency);
        const nextAmount = data.amount ?? Number(existing.amount);
        const nextMyr = convertToMyr(nextAmount, nextCurrency);

        let nextAccountId = existing.accountId;
        if (nextProvider !== existing.provider) {
          const newAccount = await tx.account.upsert({
            where: {
              userId_provider_accountLabel: {
                userId,
                provider: nextProvider,
                accountLabel: `${nextProvider} Account`,
              },
            },
            update: { lastSyncedAt: new Date() },
            create: {
              userId,
              provider: nextProvider,
              accountLabel: `${nextProvider} Account`,
              currency: nextCurrency,
              lastSyncedAt: new Date(),
            },
          });
          nextAccountId = newAccount.id;
        }

        const updated = await tx.transaction.update({
          where: { id },
          data: {
            provider: nextProvider,
            accountId: nextAccountId,
            direction: data.direction ?? existing.direction,
            amount: new Prisma.Decimal(nextAmount.toFixed(4)),
            currency: nextCurrency,
            myrEquivalent: new Prisma.Decimal(nextMyr.toFixed(4)),
            category: data.category ?? existing.category,
            merchantOrCounterparty:
              data.merchantOrCounterparty ?? existing.merchantOrCounterparty,
            referenceNo: data.referenceNo !== undefined ? data.referenceNo : existing.referenceNo,
            occurredAt: data.occurredAt ? new Date(data.occurredAt) : existing.occurredAt,
          },
        });

        await recalculateAccountBalance(existing.accountId, tx);
        const newBalance =
          nextAccountId !== existing.accountId
            ? await recalculateAccountBalance(nextAccountId, tx)
            : await recalculateAccountBalance(existing.accountId, tx);

        return { updated, newBalance };
      });

      return reply.code(200).send({
        ...serializeTransaction(result.updated),
        accountBalance: result.newBalance,
      });
    }
  );

  // Delete Transaction + Automatic Balance Recalculation (and clean pair unlink)
  app.delete(
    '/api/v1/transactions/:id',
    { preHandler: requireApiKey },
    async (request, reply) => {
      const { id } = request.params as { id: string };
      const userId = request.authUser!.id;

      const existing = await prisma.transaction.findFirst({
        where: { id, userId },
      });

      if (!existing) {
        return reply.code(404).send({ error: 'Transaction not found' });
      }

      const accountBalance = await prisma.$transaction(async (tx) => {
        if (existing.pairedTransactionId) {
          await tx.transaction.updateMany({
            where: { id: existing.pairedTransactionId, userId },
            data: { pairedTransactionId: null },
          });
        }
        await tx.transaction.delete({ where: { id } });
        return recalculateAccountBalance(existing.accountId, tx);
      });

      return reply.code(200).send({
        deleted: true,
        id,
        accountBalance,
      });
    }
  );

  // Monthly Net Cash Flow Summary, Trends, and Category Breakdown
  app.get(
    '/api/v1/analytics/summary',
    { preHandler: requireApiKey },
    async (request, reply) => {
      const schema = z.object({
        month: z.string().regex(/^\d{4}-\d{2}$/).optional(),
        provider: providerEnum.optional(),
      });
      const parsed = schema.safeParse(request.query);
      if (!parsed.success) {
        return reply.code(400).send({ error: 'Invalid query params' });
      }

      const summary = await getMonthlySummary({
        userId: request.authUser!.id,
        month: parsed.data.month,
        provider: parsed.data.provider,
      });

      return reply.code(200).send(summary);
    }
  );
}

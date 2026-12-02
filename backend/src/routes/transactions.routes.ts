import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { prisma } from '../db/prisma.js';
import { requireApiKey } from '../middleware/auth.js';
import { getMonthlySummary } from '../services/analytics.service.js';

const listQuerySchema = z.object({
  provider: z.enum(['TNG', 'CIMB', 'WISE', 'HLB']).optional(),
  direction: z.enum(['INFLOW', 'OUTFLOW', 'INTERNAL_TRANSFER']).optional(),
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

const patchTransactionSchema = z.object({
  category: z.string().min(1).max(60).optional(),
  merchantOrCounterparty: z.string().min(1).max(120).optional(),
  direction: z.enum(['INFLOW', 'OUTFLOW', 'INTERNAL_TRANSFER']).optional(),
});

export async function transactionsRoutes(app: FastifyInstance): Promise<void> {
  // List transactions with provider, search, month, and Uncategorized Review filters
  app.get(
    '/api/v1/transactions',
    { preHandler: requireApiKey },
    async (request, reply) => {
      const parsed = listQuerySchema.safeParse(request.query);
      if (!parsed.success) {
        return reply.code(400).send({ error: 'Invalid query params', details: parsed.error.flatten() });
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
          { category: { contains: q.search, mode: 'insensitive' } },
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
        items: items.map((t) => ({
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
        })),
      });
    }
  );

  // Recategorize or edit a transaction (used by Swipe-to-Recategorize in Flutter)
  app.patch(
    '/api/v1/transactions/:id',
    { preHandler: requireApiKey },
    async (request, reply) => {
      const { id } = request.params as { id: string };
      const parsed = patchTransactionSchema.safeParse(request.body);
      if (!parsed.success) {
        return reply.code(400).send({ error: 'Invalid update payload', details: parsed.error.flatten() });
      }

      const existing = await prisma.transaction.findFirst({
        where: { id, userId: request.authUser!.id },
      });

      if (!existing) {
        return reply.code(404).send({ error: 'Transaction not found' });
      }

      const updated = await prisma.transaction.update({
        where: { id },
        data: parsed.data,
      });

      return reply.code(200).send({
        id: updated.id,
        category: updated.category,
        direction: updated.direction,
        merchantOrCounterparty: updated.merchantOrCounterparty,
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
        provider: z.enum(['TNG', 'CIMB', 'WISE', 'HLB']).optional(),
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

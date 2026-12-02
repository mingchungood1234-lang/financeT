import { Prisma } from '@prisma/client';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { prisma } from '../db/prisma.js';
import { requireApiKey } from '../middleware/auth.js';
import { computeBudgetUtilization } from '../services/balance.service.js';

const monthRegex = /^\d{4}-\d{2}$/;

const upsertBudgetSchema = z.object({
  category: z.string().min(1).max(60),
  monthlyLimit: z.coerce.number().positive(),
  month: z.string().regex(monthRegex).optional(),
});

function currentMonthString(): string {
  const now = new Date();
  return `${now.getUTCFullYear()}-${String(now.getUTCMonth() + 1).padStart(2, '0')}`;
}

export async function budgetsRoutes(app: FastifyInstance): Promise<void> {
  // List user accounts & current recalculated balances
  app.get('/api/v1/accounts', { preHandler: requireApiKey }, async (request, reply) => {
    const accounts = await prisma.account.findMany({
      where: { userId: request.authUser!.id },
      orderBy: [{ provider: 'asc' }, { accountLabel: 'asc' }],
    });

    return reply.code(200).send({
      items: accounts.map((a) => ({
        id: a.id,
        provider: a.provider,
        accountLabel: a.accountLabel,
        currency: a.currency,
        currentBalance: Number(a.currentBalance),
        lastSyncedAt: a.lastSyncedAt?.toISOString() ?? null,
      })),
    });
  });

  // List monthly category budgets with live utilization from OUTFLOW transactions
  app.get('/api/v1/budgets', { preHandler: requireApiKey }, async (request, reply) => {
    const querySchema = z.object({
      month: z.string().regex(monthRegex).optional(),
    });
    const parsed = querySchema.safeParse(request.query);
    if (!parsed.success) {
      return reply.code(400).send({ error: 'Invalid month format (expected YYYY-MM)' });
    }

    const userId = request.authUser!.id;
    const month = parsed.data.month ?? currentMonthString();
    const [y, m] = month.split('-').map(Number);
    const start = new Date(Date.UTC(y, m - 1, 1));
    const end = new Date(Date.UTC(y, m, 1));

    const [budgets, outflows] = await Promise.all([
      prisma.budget.findMany({
        where: { userId, month },
        orderBy: { category: 'asc' },
      }),
      prisma.transaction.findMany({
        where: {
          userId,
          direction: 'OUTFLOW',
          occurredAt: { gte: start, lt: end },
        },
        select: { category: true, myrEquivalent: true },
      }),
    ]);

    const spentByCategory = new Map<string, number>();
    for (const tx of outflows) {
      spentByCategory.set(
        tx.category,
        (spentByCategory.get(tx.category) ?? 0) + Number(tx.myrEquivalent)
      );
    }

    return reply.code(200).send({
      month,
      items: budgets.map((b) => ({
        id: b.id,
        month: b.month,
        ...computeBudgetUtilization(
          b.category,
          Number(b.monthlyLimit),
          spentByCategory.get(b.category) ?? 0
        ),
      })),
    });
  });

  // Create or update a monthly category budget
  app.put('/api/v1/budgets', { preHandler: requireApiKey }, async (request, reply) => {
    const parsed = upsertBudgetSchema.safeParse(request.body);
    if (!parsed.success) {
      return reply
        .code(400)
        .send({ error: 'Invalid budget payload', details: parsed.error.flatten() });
    }

    const userId = request.authUser!.id;
    const month = parsed.data.month ?? currentMonthString();

    const saved = await prisma.budget.upsert({
      where: {
        userId_category_month: {
          userId,
          category: parsed.data.category,
          month,
        },
      },
      update: {
        monthlyLimit: new Prisma.Decimal(parsed.data.monthlyLimit.toFixed(4)),
      },
      create: {
        userId,
        category: parsed.data.category,
        monthlyLimit: new Prisma.Decimal(parsed.data.monthlyLimit.toFixed(4)),
        month,
      },
    });

    return reply.code(200).send({
      id: saved.id,
      category: saved.category,
      month: saved.month,
      monthlyLimit: Number(saved.monthlyLimit),
    });
  });

  // Delete a monthly category budget
  app.delete('/api/v1/budgets/:id', { preHandler: requireApiKey }, async (request, reply) => {
    const { id } = request.params as { id: string };
    const existing = await prisma.budget.findFirst({
      where: { id, userId: request.authUser!.id },
    });

    if (!existing) {
      return reply.code(404).send({ error: 'Budget not found' });
    }

    await prisma.budget.delete({ where: { id } });
    return reply.code(200).send({ deleted: true, id });
  });
}

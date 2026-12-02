import { prisma } from '../db/prisma.js';
import { ALL_PROVIDERS, type Provider } from '../types/domain.js';

export interface MonthlySummary {
  month: string;
  currency: string;
  totalInflow: number;
  totalOutflow: number;
  netCashFlow: number;
  internalTransferVolume: number;
  uncategorizedCount: number;
  categoryBreakdown: Array<{ category: string; amount: number; percentage: number }>;
  dailyTrend: Array<{ date: string; inflow: number; outflow: number }>;
  providerBalances: Array<{
    provider: Provider;
    balance: number;
    lastSyncedAt: string | null;
    transactionCount: number;
  }>;
}

export async function getMonthlySummary(params: {
  userId: string;
  month?: string; // YYYY-MM
  provider?: Provider;
}): Promise<MonthlySummary> {
  const now = new Date();
  const targetMonth =
    params.month ?? `${now.getUTCFullYear()}-${String(now.getUTCMonth() + 1).padStart(2, '0')}`;
  const [yearStr, monthStr] = targetMonth.split('-');
  const start = new Date(Date.UTC(Number(yearStr), Number(monthStr) - 1, 1, 0, 0, 0));
  const end = new Date(Date.UTC(Number(yearStr), Number(monthStr), 1, 0, 0, 0));

  const transactions = await prisma.transaction.findMany({
    where: {
      userId: params.userId,
      ...(params.provider ? { provider: params.provider } : {}),
      occurredAt: { gte: start, lt: end },
    },
    orderBy: { occurredAt: 'asc' },
  });

  const accounts = await prisma.account.findMany({
    where: { userId: params.userId },
  });

  let totalInflow = 0;
  let totalOutflow = 0;
  let internalTransferVolume = 0;
  let uncategorizedCount = 0;

  const categoryTotals = new Map<string, number>();
  const dailyMap = new Map<string, { inflow: number; outflow: number }>();
  const providerCounts = new Map<Provider, number>();

  for (const tx of transactions) {
    const myr = Number(tx.myrEquivalent);
    const dayKey = tx.occurredAt.toISOString().slice(0, 10);
    providerCounts.set(tx.provider, (providerCounts.get(tx.provider) ?? 0) + 1);

    if (tx.category === 'Uncategorized' && tx.direction !== 'INTERNAL_TRANSFER') {
      uncategorizedCount += 1;
    }

    if (tx.direction === 'INTERNAL_TRANSFER') {
      internalTransferVolume += myr;
      continue;
    }

    const dayEntry = dailyMap.get(dayKey) ?? { inflow: 0, outflow: 0 };
    if (tx.direction === 'INFLOW') {
      totalInflow += myr;
      dayEntry.inflow += myr;
    } else if (tx.direction === 'OUTFLOW') {
      totalOutflow += myr;
      dayEntry.outflow += myr;
      categoryTotals.set(tx.category, (categoryTotals.get(tx.category) ?? 0) + myr);
    }
    dailyMap.set(dayKey, dayEntry);
  }

  const categoryBreakdown = Array.from(categoryTotals.entries())
    .map(([category, amount]) => ({
      category,
      amount: Number(amount.toFixed(2)),
      percentage: totalOutflow > 0 ? Number(((amount / totalOutflow) * 100).toFixed(1)) : 0,
    }))
    .sort((a, b) => b.amount - a.amount);

  const dailyTrend = Array.from(dailyMap.entries())
    .map(([date, v]) => ({
      date,
      inflow: Number(v.inflow.toFixed(2)),
      outflow: Number(v.outflow.toFixed(2)),
    }))
    .sort((a, b) => a.date.localeCompare(b.date));

  const providerBalances = ALL_PROVIDERS.map((provider) => {
    const matchingAccounts = accounts.filter((a) => a.provider === provider);
    const latestSync = matchingAccounts
      .map((a) => a.lastSyncedAt?.getTime() ?? 0)
      .reduce((max, cur) => Math.max(max, cur), 0);
    const balance = matchingAccounts.reduce((sum, a) => sum + Number(a.currentBalance), 0);
    return {
      provider,
      balance: Number(balance.toFixed(2)),
      lastSyncedAt: latestSync > 0 ? new Date(latestSync).toISOString() : null,
      transactionCount: providerCounts.get(provider) ?? 0,
    };
  });

  return {
    month: targetMonth,
    currency: 'MYR',
    totalInflow: Number(totalInflow.toFixed(2)),
    totalOutflow: Number(totalOutflow.toFixed(2)),
    netCashFlow: Number((totalInflow - totalOutflow).toFixed(2)),
    internalTransferVolume: Number(internalTransferVolume.toFixed(2)),
    uncategorizedCount,
    categoryBreakdown,
    dailyTrend,
    providerBalances,
  };
}

/**
 * Static reference FX rates to MYR (fallback when provider does not include MYR equivalent).
 * In production, plug in BNM Open API / Wise Rates API / ExchangeRate-API with Redis caching.
 */
const RATES_TO_MYR: Record<string, number> = {
  MYR: 1.0,
  RM: 1.0,
  USD: 4.45,
  SGD: 3.31,
  EUR: 4.82,
  GBP: 5.65,
  AUD: 2.92,
  JPY: 0.0295,
  THB: 0.13,
  IDR: 0.00028,
  CNY: 0.615,
  HKD: 0.57,
  KRW: 0.0032,
  TWD: 0.138,
};

export function normalizeCurrency(raw: string | undefined | null): string {
  if (!raw) return 'MYR';
  const upper = raw.trim().toUpperCase();
  if (upper === 'RM' || upper === 'MYR') return 'MYR';
  if (upper === '$') return 'USD';
  if (upper === 'S$') return 'SGD';
  if (upper === '€') return 'EUR';
  if (upper === '£') return 'GBP';
  return upper.slice(0, 3);
}

export function convertToMyr(amount: number, currency: string): number {
  const code = normalizeCurrency(currency);
  const rate = RATES_TO_MYR[code] ?? 1.0;
  return Number((amount * rate).toFixed(4));
}

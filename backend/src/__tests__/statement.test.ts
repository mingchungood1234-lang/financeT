import { describe, expect, it } from 'vitest';
import { parseCsvStatement, parseStatementText } from '../parsers/statement.parser.js';

describe('Monthly PDF / CSV Statement Parser', () => {
  it('parses TNG CSV statement and classifies FPX reload as INTERNAL_TRANSFER', () => {
    const csv = [
      'Date,Description,Reference No,Amount,Currency',
      '2026-11-15,ZUS COFFEE KLCC,TNG001,-14.50,MYR',
      '2026-11-15,Reload via FPX CIMB,FPX002,100.00,MYR',
      '2026-11-16,DuitNow from SARAH,DN003,35.00,MYR',
    ].join('\n');

    const entries = parseCsvStatement(csv, 'TNG');
    expect(entries).toHaveLength(3);
    expect(entries[0]).toMatchObject({
      direction: 'OUTFLOW',
      amount: 14.5,
      category: 'Food & Dining',
    });
    expect(entries[1]).toMatchObject({
      direction: 'INTERNAL_TRANSFER',
      amount: 100,
      category: 'Wallet Reload / Transfer',
    });
    expect(entries[2]).toMatchObject({
      direction: 'INFLOW',
      amount: 35,
    });
  });

  it('parses HLB PDF statement text lines', () => {
    const pdfText = `
HONG LEONG BANK MONTHLY E-STATEMENT
15/11/2026 DUITNOW QR ORIENTAL KOPI DR 18.90
16/11/2026 JAYA GROCER INTERMARK -68.50
28/11/2026 IBG SALARY CREDIT CR 5,800.00
    `;

    const entries = parseStatementText(pdfText, 'HLB');
    expect(entries).toHaveLength(3);
    expect(entries[0]).toMatchObject({
      provider: 'HLB',
      direction: 'OUTFLOW',
      amount: 18.9,
      category: 'Food & Dining',
    });
    expect(entries[1]).toMatchObject({
      direction: 'OUTFLOW',
      amount: 68.5,
      category: 'Groceries',
    });
    expect(entries[2]).toMatchObject({
      direction: 'INFLOW',
      amount: 5800,
      category: 'Salary & Income',
    });
  });
});

import { describe, expect, it } from 'vitest';
import { cimbParser } from '../parsers/cimb.parser.js';
import { hlbParser } from '../parsers/hlb.parser.js';
import { detectProviderFromEmail, detectProviderFromPackage } from '../parsers/index.js';
import { tngParser } from '../parsers/tng.parser.js';
import { wiseParser } from '../parsers/wise.parser.js';

describe('Touch n Go eWallet (TNG) Parser', () => {
  it('classifies QR merchant payment as OUTFLOW and categorizes Zus Coffee', () => {
    const result = tngParser.parse({
      title: 'Payment Successful',
      body: 'You have paid RM14.50 to ZUS COFFEE KLCC via DuitNow QR. Ref No: TNG202611150091',
      receivedAt: new Date('2026-11-15T08:30:00Z'),
    });

    expect(result).not.toBeNull();
    expect(result?.provider).toBe('TNG');
    expect(result?.direction).toBe('OUTFLOW');
    expect(result?.amount).toBe(14.5);
    expect(result?.currency).toBe('MYR');
    expect(result?.merchantOrCounterparty).toBe('ZUS COFFEE KLCC');
    expect(result?.category).toBe('Food & Dining');
    expect(result?.referenceNo).toBe('TNG202611150091');
  });

  it('classifies FPX/Card self-reload as INTERNAL_TRANSFER (never inflates income)', () => {
    const result = tngParser.parse({
      title: 'Reload Successful',
      body: 'Reload of RM100.00 via FPX CIMB Bank was successful. Ref: FPX99281726',
      receivedAt: new Date('2026-11-15T09:00:00Z'),
    });

    expect(result).not.toBeNull();
    expect(result?.direction).toBe('INTERNAL_TRANSFER');
    expect(result?.amount).toBe(100);
    expect(result?.category).toBe('Wallet Reload / Transfer');
    expect(result?.referenceNo).toBe('FPX99281726');
  });

  it('classifies incoming DuitNow P2P transfer as INFLOW', () => {
    const result = tngParser.parse({
      title: 'Money Received',
      body: 'You have received RM45.00 from AHMAD FARHAN BIN ALI via DuitNow. Ref: DN88210041',
    });

    expect(result).not.toBeNull();
    expect(result?.direction).toBe('INFLOW');
    expect(result?.amount).toBe(45);
    expect(result?.merchantOrCounterparty).toBe('AHMAD FARHAN BIN ALI');
    expect(result?.category).toBe('Uncategorized');
  });

  it('parses RFID toll deductions as OUTFLOW under Transport & Tolls', () => {
    const result = tngParser.parse({
      title: 'RFID Toll Deduction',
      body: 'RM3.40 was deducted for PLUS RFID Toll Sg Besi.',
    });

    expect(result).not.toBeNull();
    expect(result?.direction).toBe('OUTFLOW');
    expect(result?.amount).toBe(3.4);
    expect(result?.category).toBe('Transport & Tolls');
  });
});

describe('CIMB OCTO & Email Parser', () => {
  it('parses outgoing DuitNow/FPX transfer to TNG eWallet', () => {
    const result = cimbParser.parse({
      title: 'CIMB OCTO Alert',
      body: 'RM100.00 has been transferred to TOUCH N GO EWALLET via FPX. Ref: CIMB77123456',
    });

    expect(result).not.toBeNull();
    expect(result?.provider).toBe('CIMB');
    expect(result?.direction).toBe('OUTFLOW');
    expect(result?.amount).toBe(100);
    expect(result?.merchantOrCounterparty).toBe('TOUCH N GO EWALLET');
    expect(result?.referenceNo).toBe('CIMB77123456');
  });

  it('parses incoming IBG salary credit as INFLOW', () => {
    const result = cimbParser.parse({
      subject: 'CIMB Clicks: Incoming IBG Credit Alert',
      body: 'Dear Customer, you have received RM5,800.00 via IBG from ACME TECH SALARY PAYROLL. Ref: IBG2026112801',
    });

    expect(result).not.toBeNull();
    expect(result?.direction).toBe('INFLOW');
    expect(result?.amount).toBe(5800);
    expect(result?.category).toBe('Salary & Income');
  });

  it('parses CIMB card spend', () => {
    const result = cimbParser.parse({
      title: 'CIMB Card Alert',
      body: 'MYR 89.90 was spent on your CIMB Debit Card at UNIQLO MY PAVILION.',
    });

    expect(result).not.toBeNull();
    expect(result?.direction).toBe('OUTFLOW');
    expect(result?.amount).toBe(89.9);
    expect(result?.merchantOrCounterparty).toBe('UNIQLO MY PAVILION');
    expect(result?.category).toBe('Shopping');
  });
});

describe('Hong Leong Bank (HLB Connect) Parser', () => {
  it('parses HLB card spend alert', () => {
    const result = hlbParser.parse({
      title: 'HLB Connect Mobile Alert',
      body: 'HLB Alert: MYR 68.50 spent on your HLB Card ending 4821 at JAYA GROCER INTERMARK on 16/11/2026.',
    });

    expect(result).not.toBeNull();
    expect(result?.provider).toBe('HLB');
    expect(result?.direction).toBe('OUTFLOW');
    expect(result?.amount).toBe(68.5);
    expect(result?.merchantOrCounterparty).toBe('JAYA GROCER INTERMARK');
    expect(result?.category).toBe('Groceries');
  });

  it('parses HLB DuitNow QR payment', () => {
    const result = hlbParser.parse({
      title: 'HLB Connect',
      body: 'DuitNow QR payment of RM18.90 to ORIENTAL KOPI TRX is successful. Ref: HLB99102834',
    });

    expect(result).not.toBeNull();
    expect(result?.direction).toBe('OUTFLOW');
    expect(result?.amount).toBe(18.9);
    expect(result?.merchantOrCounterparty).toBe('ORIENTAL KOPI TRX');
    expect(result?.category).toBe('Food & Dining');
  });

  it('parses HLB incoming account credit', () => {
    const result = hlbParser.parse({
      title: 'HLB Connect',
      body: 'Your account has been credited with RM1,200.00 from LIM WEI JIE.',
    });

    expect(result).not.toBeNull();
    expect(result?.direction).toBe('INFLOW');
    expect(result?.amount).toBe(1200);
    expect(result?.merchantOrCounterparty).toBe('LIM WEI JIE');
  });
});

describe('Wise Multi-Currency Parser', () => {
  it('preserves original USD amount and explicit MYR equivalent', () => {
    const result = wiseParser.parse({
      title: 'Wise Card',
      body: 'You spent 12.50 USD at OPENAI (MYR 55.63).',
    });

    expect(result).not.toBeNull();
    expect(result?.provider).toBe('WISE');
    expect(result?.direction).toBe('OUTFLOW');
    expect(result?.amount).toBe(12.5);
    expect(result?.currency).toBe('USD');
    expect(result?.myrEquivalent).toBe(55.63);
    expect(result?.merchantOrCounterparty).toBe('OPENAI');
    expect(result?.category).toBe('Bills & Utilities');
  });

  it('computes MYR equivalent via FX fallback when not stated in notification', () => {
    const result = wiseParser.parse({
      title: 'Wise',
      body: 'You paid 15.00 SGD to GRAB SG.',
    });

    expect(result).not.toBeNull();
    expect(result?.currency).toBe('SGD');
    expect(result?.amount).toBe(15);
    expect(result?.myrEquivalent).toBeGreaterThan(45);
  });

  it('parses incoming Wise transfer in USD', () => {
    const result = wiseParser.parse({
      subject: 'You received 1,250.00 USD',
      body: 'You received 1,250.00 USD from ACME GLOBAL LLC.',
    });

    expect(result).not.toBeNull();
    expect(result?.direction).toBe('INFLOW');
    expect(result?.amount).toBe(1250);
    expect(result?.currency).toBe('USD');
    expect(result?.merchantOrCounterparty).toBe('ACME GLOBAL LLC');
  });
});

describe('Provider Detection Helpers', () => {
  it('maps Android package names strictly to providers', () => {
    expect(detectProviderFromPackage('my.com.tngdigital.ewallet')).toBe('TNG');
    expect(detectProviderFromPackage('com.cimbmalaysia.octo')).toBe('CIMB');
    expect(detectProviderFromPackage('my.com.cimb.octo')).toBe('CIMB');
    expect(detectProviderFromPackage('my.com.hongleong.hlbconnect')).toBe('HLB');
    expect(detectProviderFromPackage('com.transferwise.android')).toBe('WISE');
    expect(detectProviderFromPackage('com.whatsapp')).toBeNull();
  });

  it('detects provider from sender domain or forwarded email body', () => {
    expect(detectProviderFromEmail('alerts@cimbclicks.com.my')).toBe('CIMB');
    expect(detectProviderFromEmail('noreply@wise.com')).toBe('WISE');
    expect(detectProviderFromEmail('no-reply@tngdigital.com.my')).toBe('TNG');
    expect(
      detectProviderFromEmail('user@gmail.com', 'Fwd: Touch \'n Go eWallet Receipt', 'Paid RM10.00')
    ).toBe('TNG');
  });
});

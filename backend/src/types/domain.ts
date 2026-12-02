export type Provider = 'TNG' | 'CIMB' | 'WISE' | 'HLB';
export type TransactionDirection = 'INFLOW' | 'OUTFLOW' | 'INTERNAL_TRANSFER';
export type SourceChannel =
  | 'ANDROID_PUSH'
  | 'EMAIL'
  | 'IOS_SHARE'
  | 'IOS_SHORTCUT'
  | 'PDF_STATEMENT';

export const PACKAGE_TO_PROVIDER: Record<string, Provider> = {
  'my.com.tngdigital.ewallet': 'TNG',
  'com.cimbmalaysia.octo': 'CIMB',
  'my.com.cimb.octo': 'CIMB',
  'my.com.hongleong.hlbconnect': 'HLB',
  'com.transferwise.android': 'WISE',
};

export const EMAIL_DOMAIN_TO_PROVIDER: Record<string, Provider> = {
  'tngdigital.com.my': 'TNG',
  'touchngo.com.my': 'TNG',
  'cimbclicks.com.my': 'CIMB',
  'cimb.com': 'CIMB',
  'cimb.com.my': 'CIMB',
  'hlbb.hongleong.com.my': 'HLB',
  'hongleong.com.my': 'HLB',
  'wise.com': 'WISE',
  'transferwise.com': 'WISE',
};

export interface ParsedTransaction {
  provider: Provider;
  direction: TransactionDirection;
  amount: number;
  currency: string;
  myrEquivalent?: number;
  merchantOrCounterparty: string;
  category?: string;
  referenceNo?: string | null;
  occurredAt: Date;
  accountLabel?: string;
  confidence: number;
  parserUsed: string;
}

export interface IngestContext {
  userId: string;
  sourceChannel: SourceChannel;
  rawPayload: Record<string, unknown>;
}

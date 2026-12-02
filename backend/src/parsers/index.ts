import {
  EMAIL_DOMAIN_TO_PROVIDER,
  PACKAGE_TO_PROVIDER,
  type AutomatedProvider,
  type ParsedTransaction,
  type Provider,
} from '../types/domain.js';
import { cimbParser } from './cimb.parser.js';
import { hlbParser } from './hlb.parser.js';
import { parseWithLlmFallback } from './llm-fallback.parser.js';
import { tngParser } from './tng.parser.js';
import type { ParserInput, ProviderParser } from './types.js';
import { wiseParser } from './wise.parser.js';

const PARSER_MAP: Record<AutomatedProvider, ProviderParser> = {
  TNG: tngParser,
  CIMB: cimbParser,
  HLB: hlbParser,
  WISE: wiseParser,
};

export function detectProviderFromPackage(packageName: string): AutomatedProvider | null {
  return PACKAGE_TO_PROVIDER[packageName.trim()] ?? null;
}

export function detectProviderFromEmail(
  sender: string,
  subject?: string,
  body?: string
): AutomatedProvider | null {
  const lowerSender = sender.toLowerCase();
  for (const [domain, provider] of Object.entries(EMAIL_DOMAIN_TO_PROVIDER)) {
    if (lowerSender.includes(domain)) {
      return provider;
    }
  }
  // Fallback heuristics for forwarded emails where From header is the user's own Gmail
  const haystack = `${subject ?? ''} ${body ?? ''}`.toLowerCase();
  if (haystack.includes('touch \'n go') || haystack.includes('tng ewallet') || haystack.includes('tngdigital')) {
    return 'TNG';
  }
  if (haystack.includes('cimb octo') || haystack.includes('cimb clicks') || haystack.includes('cimb bank')) {
    return 'CIMB';
  }
  if (haystack.includes('hlb connect') || haystack.includes('hong leong bank')) {
    return 'HLB';
  }
  if (haystack.includes('wise.com') || haystack.includes('wise card') || haystack.includes('transferwise')) {
    return 'WISE';
  }
  return null;
}

export async function parseTransactionPayload(params: {
  provider: AutomatedProvider;
  input: ParserInput;
  allowLlmFallback?: boolean;
}): Promise<ParsedTransaction | null> {
  const parser = PARSER_MAP[params.provider];
  const regexResult = parser.parse(params.input);
  if (regexResult) {
    return regexResult;
  }

  if (params.allowLlmFallback !== false) {
    const combined = [params.input.title, params.input.subject, params.input.body]
      .filter(Boolean)
      .join('\n');
    return parseWithLlmFallback({
      provider: params.provider,
      text: combined,
      receivedAt: params.input.receivedAt,
    });
  }

  return null;
}

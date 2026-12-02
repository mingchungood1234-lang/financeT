import { z } from 'zod';
import { env } from '../config/env.js';
import type { ParsedTransaction, Provider } from '../types/domain.js';
import { categorizeTransaction } from '../utils/categorizer.js';
import { convertToMyr, normalizeCurrency } from '../utils/fx.js';

const llmResponseSchema = z.object({
  direction: z.enum(['INFLOW', 'OUTFLOW', 'INTERNAL_TRANSFER']),
  amount: z.number().positive(),
  currency: z.string().min(2).max(5).default('MYR'),
  merchantOrCounterparty: z.string().min(1),
  referenceNo: z.string().nullable().optional(),
  occurredAt: z.string().optional(),
});

const SYSTEM_PROMPT = `You extract structured Malaysian banking/eWallet transaction JSON from unseen notification or email templates.
Rules:
- Touch 'n Go eWallet self-reloads via FPX or card MUST be classified as "INTERNAL_TRANSFER".
- Incoming DuitNow transfers or credits are "INFLOW".
- Merchant payments, QR spends, card spends, and outgoing transfers are "OUTFLOW".
- Return ONLY strict JSON with keys: direction, amount, currency, merchantOrCounterparty, referenceNo.`;

export async function parseWithLlmFallback(params: {
  provider: Provider;
  text: string;
  receivedAt?: Date;
}): Promise<ParsedTransaction | null> {
  if (env.LLM_PROVIDER === 'none') {
    return null;
  }

  let rawJsonText: string | null = null;

  if (env.LLM_PROVIDER === 'gemini' && env.GEMINI_API_KEY) {
    const response = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=${env.GEMINI_API_KEY}`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          contents: [
            {
              role: 'user',
              parts: [
                {
                  text: `${SYSTEM_PROMPT}\n\nProvider: ${params.provider}\nPayload: ${params.text}`,
                },
              ],
            },
          ],
          generationConfig: {
            responseMimeType: 'application/json',
            temperature: 0,
          },
        }),
      }
    );

    if (response.ok) {
      const json = (await response.json()) as {
        candidates?: Array<{ content?: { parts?: Array<{ text?: string }> } }>;
      };
      rawJsonText = json.candidates?.[0]?.content?.parts?.[0]?.text ?? null;
    }
  } else if (env.LLM_PROVIDER === 'openai' && env.OPENAI_API_KEY) {
    const response = await fetch('https://api.openai.com/v1/chat/completions', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${env.OPENAI_API_KEY}`,
      },
      body: JSON.stringify({
        model: 'gpt-4o-mini',
        temperature: 0,
        response_format: { type: 'json_object' },
        messages: [
          { role: 'system', content: SYSTEM_PROMPT },
          {
            role: 'user',
            content: `Provider: ${params.provider}\nPayload: ${params.text}`,
          },
        ],
      }),
    });

    if (response.ok) {
      const json = (await response.json()) as {
        choices?: Array<{ message?: { content?: string } }>;
      };
      rawJsonText = json.choices?.[0]?.message?.content ?? null;
    }
  }

  if (!rawJsonText) return null;

  try {
    const parsed = llmResponseSchema.parse(JSON.parse(rawJsonText));
    const currency = normalizeCurrency(parsed.currency);
    return {
      provider: params.provider,
      direction: parsed.direction,
      amount: parsed.amount,
      currency,
      myrEquivalent: convertToMyr(parsed.amount, currency),
      merchantOrCounterparty: parsed.merchantOrCounterparty,
      category: categorizeTransaction(parsed.merchantOrCounterparty, parsed.direction),
      referenceNo: parsed.referenceNo ?? null,
      occurredAt: parsed.occurredAt ? new Date(parsed.occurredAt) : (params.receivedAt ?? new Date()),
      accountLabel: `${params.provider} Account`,
      confidence: 0.78,
      parserUsed: `llm_${env.LLM_PROVIDER}`,
    };
  } catch {
    return null;
  }
}

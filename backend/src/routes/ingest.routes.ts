import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { prisma } from '../db/prisma.js';
import { requireApiKey } from '../middleware/auth.js';
import {
  detectProviderFromEmail,
  detectProviderFromPackage,
  parseTransactionPayload,
} from '../parsers/index.js';
import { parseStatementFile } from '../parsers/statement.parser.js';
import { handleGmailVerificationEmail } from '../services/gmail-verification.service.js';
import { ingestParsedTransaction } from '../services/ingestion.service.js';
import type { Provider } from '../types/domain.js';

const androidNotificationSchema = z.object({
  packageName: z.string().min(3),
  title: z.string().optional().default(''),
  text: z.string().min(1),
  postedAt: z.string().datetime().optional(),
  notificationKey: z.string().optional(),
});

const inboundEmailSchema = z.object({
  to: z.string().min(3),
  from: z.string().min(3),
  subject: z.string().optional().default(''),
  textBody: z.string().optional().default(''),
  htmlBody: z.string().optional().default(''),
  receivedAt: z.string().datetime().optional(),
});

const iosShortcutWebhookSchema = z.object({
  provider: z.enum(['TNG', 'CIMB', 'WISE', 'HLB']),
  direction: z.enum(['INFLOW', 'OUTFLOW', 'INTERNAL_TRANSFER']).default('OUTFLOW'),
  amount: z.coerce.number().positive(),
  currency: z.string().min(2).max(5).default('MYR'),
  merchantOrCounterparty: z.string().min(1),
  referenceNo: z.string().optional(),
  occurredAt: z.string().datetime().optional(),
  rawText: z.string().optional(),
  channel: z.enum(['IOS_SHORTCUT', 'IOS_SHARE']).default('IOS_SHORTCUT'),
});

function extractEmailAddress(raw: string): string {
  const match = raw.match(/<([^>]+)>/);
  return (match?.[1] ?? raw).trim().toLowerCase();
}

export async function ingestRoutes(app: FastifyInstance): Promise<void> {
  // 1. Android Real-Time Notification Listener Ingestion (single or batch offline flush)
  app.post(
    '/api/v1/ingest/notification',
    { preHandler: requireApiKey },
    async (request, reply) => {
      const userId = request.authUser!.id;
      const body = request.body;
      const items = Array.isArray(body) ? body : [body];

      const results = [];
      for (const item of items) {
        const parsedInput = androidNotificationSchema.safeParse(item);
        if (!parsedInput.success) {
          results.push({ status: 'INVALID', errors: parsedInput.error.flatten() });
          continue;
        }

        const data = parsedInput.data;
        const provider = detectProviderFromPackage(data.packageName);
        if (!provider) {
          results.push({ status: 'IGNORED_PACKAGE', packageName: data.packageName });
          continue;
        }

        const parsedTx = await parseTransactionPayload({
          provider,
          input: {
            title: data.title,
            body: data.text,
            receivedAt: data.postedAt ? new Date(data.postedAt) : new Date(),
          },
        });

        if (!parsedTx) {
          results.push({ status: 'UNPARSED', provider });
          continue;
        }

        const ingestResult = await ingestParsedTransaction(parsedTx, {
          userId,
          sourceChannel: 'ANDROID_PUSH',
          rawPayload: data as unknown as Record<string, unknown>,
        });
        results.push({ ...ingestResult, provider });
      }

      return reply.code(200).send({ processed: results.length, results });
    }
  );

  // 2. Cross-Platform Email Auto-Forwarding Webhook (Cloudflare Email Workers / Postmark / Inbound JSON)
  app.post('/api/v1/ingest/email', async (request, reply) => {
    const parsedInput = inboundEmailSchema.safeParse(request.body);
    if (!parsedInput.success) {
      return reply.code(400).send({
        error: 'Invalid inbound email payload',
        details: parsedInput.error.flatten(),
      });
    }

    const email = parsedInput.data;
    const recipientAlias = extractEmailAddress(email.to);
    const user = await prisma.user.findUnique({
      where: { inboundEmailAlias: recipientAlias },
    });

    if (!user) {
      return reply.code(404).send({ error: 'Unknown inbound email alias', alias: recipientAlias });
    }

    // Zero-Click Gmail Forwarding Verification Interceptor
    const gmailCheck = await handleGmailVerificationEmail({
      userId: user.id,
      from: email.from,
      subject: email.subject,
      textBody: email.textBody,
      htmlBody: email.htmlBody,
    });

    if (gmailCheck.handled) {
      return reply.code(200).send({
        status: 'GMAIL_FORWARDING_VERIFIED',
        autoConfirmed: gmailCheck.autoConfirmed,
        confirmationCode: gmailCheck.confirmationCode,
      });
    }

    const bodyText = email.textBody || email.htmlBody.replace(/<[^>]+>/g, ' ');
    const provider = detectProviderFromEmail(email.from, email.subject, bodyText);
    if (!provider) {
      return reply.code(200).send({ status: 'IGNORED_SENDER', from: email.from });
    }

    const parsedTx = await parseTransactionPayload({
      provider,
      input: {
        subject: email.subject,
        sender: email.from,
        body: bodyText,
        receivedAt: email.receivedAt ? new Date(email.receivedAt) : new Date(),
      },
    });

    if (!parsedTx) {
      return reply.code(200).send({ status: 'UNPARSED', provider });
    }

    const ingestResult = await ingestParsedTransaction(parsedTx, {
      userId: user.id,
      sourceChannel: 'EMAIL',
      rawPayload: {
        from: email.from,
        subject: email.subject,
        receivedAt: email.receivedAt,
        snippet: bodyText.slice(0, 500),
      },
    });

    return reply.code(200).send({ ...ingestResult, provider });
  });

  // 3. iOS Shortcuts & Share Sheet Webhook (authenticated via X-API-Key)
  app.post(
    '/api/v1/ingest/webhook',
    { preHandler: requireApiKey },
    async (request, reply) => {
      const userId = request.authUser!.id;
      const parsedInput = iosShortcutWebhookSchema.safeParse(request.body);
      if (!parsedInput.success) {
        return reply.code(400).send({
          error: 'Invalid webhook payload',
          details: parsedInput.error.flatten(),
        });
      }

      const data = parsedInput.data;
      // If rawText is provided without structured details, attempt provider parser first
      const occurredAt = data.occurredAt ? new Date(data.occurredAt) : new Date();
      const parsedTx =
        (data.rawText
          ? await parseTransactionPayload({
              provider: data.provider,
              input: { body: data.rawText, receivedAt: occurredAt },
            })
          : null) ?? {
          provider: data.provider,
          direction: data.direction,
          amount: data.amount,
          currency: data.currency,
          merchantOrCounterparty: data.merchantOrCounterparty,
          referenceNo: data.referenceNo ?? null,
          occurredAt,
          accountLabel: `${data.provider} Apple Pay`,
          confidence: 0.99,
          parserUsed: 'ios_shortcut_structured',
        };

      const ingestResult = await ingestParsedTransaction(parsedTx, {
        userId,
        sourceChannel: data.channel,
        rawPayload: data as unknown as Record<string, unknown>,
      });

      return reply.code(200).send(ingestResult);
    }
  );

  // 4. Monthly PDF / CSV Statement Backfill (multipart upload)
  app.post(
    '/api/v1/ingest/statement',
    { preHandler: requireApiKey },
    async (request, reply) => {
      const userId = request.authUser!.id;
      const file = await request.file();
      if (!file) {
        return reply.code(400).send({ error: 'Missing statement file upload' });
      }

      const providerField = (file.fields.provider as { value?: string } | undefined)?.value;
      const providerSchema = z.enum(['TNG', 'CIMB', 'WISE', 'HLB']);
      const providerResult = providerSchema.safeParse(providerField?.toUpperCase());
      if (!providerResult.success) {
        return reply.code(400).send({
          error: 'Missing or invalid provider field (must be TNG, CIMB, WISE, or HLB)',
        });
      }

      const provider: Provider = providerResult.data;
      const buffer = await file.toBuffer();
      const entries = await parseStatementFile({
        buffer,
        filename: file.filename,
        provider,
      });

      let created = 0;
      let duplicates = 0;
      let paired = 0;

      for (const entry of entries) {
        const result = await ingestParsedTransaction(entry, {
          userId,
          sourceChannel: 'PDF_STATEMENT',
          rawPayload: {
            filename: file.filename,
            provider,
            merchant: entry.merchantOrCounterparty,
            amount: entry.amount,
          },
        });
        if (result.status === 'CREATED') created += 1;
        else if (result.status === 'DUPLICATE') duplicates += 1;
        else if (result.status === 'PAIRED_INTERNAL_TRANSFER') paired += 1;
      }

      return reply.code(200).send({
        filename: file.filename,
        provider,
        totalParsed: entries.length,
        created,
        duplicatesSkipped: duplicates,
        pairedInternalTransfers: paired,
      });
    }
  );
}

import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { env } from '../config/env.js';
import { prisma } from '../db/prisma.js';
import { requireApiKey } from '../middleware/auth.js';
import { generateApiKey, generateInboundAlias, hashApiKey } from '../utils/crypto.js';

const registerSchema = z.object({
  email: z.string().email(),
  baseCurrency: z.string().length(3).default('MYR'),
});

export async function onboardingRoutes(app: FastifyInstance): Promise<void> {
  // Register or fetch user and issue X-API-Key + unique inbound forwarding alias
  app.post('/api/v1/onboarding/register', async (request, reply) => {
    const parsed = registerSchema.safeParse(request.body);
    if (!parsed.success) {
      return reply.code(400).send({ error: 'Invalid email', details: parsed.error.flatten() });
    }

    const email = parsed.data.email.toLowerCase().trim();
    const apiKey = generateApiKey();
    const apiKeyHash = hashApiKey(apiKey);
    const inboundEmailAlias = generateInboundAlias(env.INBOUND_EMAIL_DOMAIN);

    const existing = await prisma.user.findUnique({ where: { email } });
    if (existing) {
      const updated = await prisma.user.update({
        where: { id: existing.id },
        data: { apiKeyHash },
      });
      return reply.code(200).send({
        userId: updated.id,
        email: updated.email,
        apiKey,
        inboundEmailAlias: updated.inboundEmailAlias,
        forwardingVerified: updated.forwardingVerified,
        bankFilterQuery: 'from:(tngdigital.com.my OR cimbclicks.com.my OR wise.com OR hongleong.com.my)',
      });
    }

    const created = await prisma.user.create({
      data: {
        email,
        apiKeyHash,
        inboundEmailAlias,
        baseCurrency: parsed.data.baseCurrency.toUpperCase(),
      },
    });

    return reply.code(201).send({
      userId: created.id,
      email: created.email,
      apiKey,
      inboundEmailAlias: created.inboundEmailAlias,
      forwardingVerified: created.forwardingVerified,
      bankFilterQuery: 'from:(tngdigital.com.my OR cimbclicks.com.my OR wise.com OR hongleong.com.my)',
    });
  });

  // Live Forwarding Verification Poller endpoint for Flutter Setup Wizard
  app.get(
    '/api/v1/onboarding/forwarding-status',
    { preHandler: requireApiKey },
    async (request, reply) => {
      const user = await prisma.user.findUniqueOrThrow({
        where: { id: request.authUser!.id },
        select: {
          inboundEmailAlias: true,
          forwardingVerified: true,
          forwardingConfirmationCode: true,
        },
      });

      return reply.code(200).send({
        status: user.forwardingVerified ? 'VERIFIED' : 'PENDING',
        forwardingVerified: user.forwardingVerified,
        inboundEmailAlias: user.inboundEmailAlias,
        confirmationCode: user.forwardingConfirmationCode,
        bankFilterQuery: 'from:(tngdigital.com.my OR cimbclicks.com.my OR wise.com OR hongleong.com.my)',
      });
    }
  );
}

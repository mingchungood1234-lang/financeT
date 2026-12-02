import type { FastifyReply, FastifyRequest } from 'fastify';
import { prisma } from '../db/prisma.js';
import { hashApiKey } from '../utils/crypto.js';

declare module 'fastify' {
  interface FastifyRequest {
    authUser?: {
      id: string;
      email: string;
      inboundEmailAlias: string;
      forwardingVerified: boolean;
      baseCurrency: string;
    };
  }
}

export async function requireApiKey(
  request: FastifyRequest,
  reply: FastifyReply
): Promise<void> {
  const apiKey = request.headers['x-api-key'];
  if (!apiKey || typeof apiKey !== 'string') {
    reply.code(401).send({ error: 'Missing X-API-Key header' });
    return;
  }

  const apiKeyHash = hashApiKey(apiKey);
  const user = await prisma.user.findUnique({
    where: { apiKeyHash },
    select: {
      id: true,
      email: true,
      inboundEmailAlias: true,
      forwardingVerified: true,
      baseCurrency: true,
    },
  });

  if (!user) {
    reply.code(401).send({ error: 'Invalid API key' });
    return;
  }

  request.authUser = user;
}

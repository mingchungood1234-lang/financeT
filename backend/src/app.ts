import cors from '@fastify/cors';
import multipart from '@fastify/multipart';
import Fastify, { type FastifyInstance } from 'fastify';
import { budgetsRoutes } from './routes/budgets.routes.js';
import { ingestRoutes } from './routes/ingest.routes.js';
import { onboardingRoutes } from './routes/onboarding.routes.js';
import { transactionsRoutes } from './routes/transactions.routes.js';

export function buildApp(): FastifyInstance {
  const app = Fastify({
    logger: {
      level: process.env.NODE_ENV === 'test' ? 'silent' : 'info',
    },
  });

  app.register(cors, {
    origin: true,
    methods: ['GET', 'POST', 'PATCH', 'DELETE', 'OPTIONS'],
  });

  app.register(multipart, {
    limits: {
      fileSize: 15 * 1024 * 1024, // 15 MB PDF/CSV limit
    },
  });

  app.get('/health', async () => ({
    status: 'ok',
    service: 'financet-backend',
    timestamp: new Date().toISOString(),
  }));

  app.register(onboardingRoutes);
  app.register(ingestRoutes);
  app.register(transactionsRoutes);
  app.register(budgetsRoutes);

  return app;
}

import 'dotenv/config';
import { z } from 'zod';

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  PORT: z.coerce.number().int().positive().default(3000),
  HOST: z.string().default('0.0.0.0'),
  DATABASE_URL: z
    .string()
    .default('postgresql://financet:financet_secret@localhost:5432/financet?schema=public'),
  INBOUND_EMAIL_DOMAIN: z.string().default('parse.yourdomain.com'),
  WEBHOOK_SHARED_SECRET: z.string().default('dev-inbound-email-webhook-secret'),
  LLM_PROVIDER: z.enum(['none', 'gemini', 'openai']).default('none'),
  GEMINI_API_KEY: z.string().optional(),
  OPENAI_API_KEY: z.string().optional(),
});

export const env = envSchema.parse(process.env);
export type Env = z.infer<typeof envSchema>;

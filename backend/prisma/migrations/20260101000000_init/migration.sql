-- FinanceT Initial PostgreSQL Migration
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE TYPE "Provider" AS ENUM ('TNG', 'CIMB', 'WISE', 'HLB');
CREATE TYPE "TransactionDirection" AS ENUM ('INFLOW', 'OUTFLOW', 'INTERNAL_TRANSFER');
CREATE TYPE "SourceChannel" AS ENUM ('ANDROID_PUSH', 'EMAIL', 'IOS_SHARE', 'IOS_SHORTCUT', 'PDF_STATEMENT');

CREATE TABLE "users" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "email" TEXT NOT NULL,
    "api_key_hash" TEXT NOT NULL,
    "inbound_email_alias" TEXT NOT NULL,
    "forwarding_verified" BOOLEAN NOT NULL DEFAULT false,
    "forwarding_confirmation_code" TEXT,
    "base_currency" VARCHAR(3) NOT NULL DEFAULT 'MYR',
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "users_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "accounts" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "provider" "Provider" NOT NULL,
    "account_label" TEXT NOT NULL,
    "currency" VARCHAR(3) NOT NULL DEFAULT 'MYR',
    "current_balance" DECIMAL(14,4) NOT NULL DEFAULT 0,
    "last_synced_at" TIMESTAMP(3),
    CONSTRAINT "accounts_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "transactions" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "account_id" UUID NOT NULL,
    "provider" "Provider" NOT NULL,
    "direction" "TransactionDirection" NOT NULL,
    "amount" DECIMAL(14,4) NOT NULL,
    "currency" VARCHAR(3) NOT NULL DEFAULT 'MYR',
    "myr_equivalent" DECIMAL(14,4) NOT NULL,
    "merchant_or_counterparty" TEXT NOT NULL,
    "category" TEXT NOT NULL DEFAULT 'Uncategorized',
    "reference_no" TEXT,
    "source_channel" "SourceChannel" NOT NULL,
    "fingerprint_hash" TEXT NOT NULL,
    "paired_transaction_id" UUID,
    "raw_payload" JSONB NOT NULL,
    "occurred_at" TIMESTAMP(3) NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "transactions_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "users_email_key" ON "users"("email");
CREATE UNIQUE INDEX "users_api_key_hash_key" ON "users"("api_key_hash");
CREATE UNIQUE INDEX "users_inbound_email_alias_key" ON "users"("inbound_email_alias");

CREATE UNIQUE INDEX "accounts_user_id_provider_account_label_key" ON "accounts"("user_id", "provider", "account_label");
CREATE INDEX "accounts_user_id_provider_idx" ON "accounts"("user_id", "provider");

CREATE UNIQUE INDEX "transactions_fingerprint_hash_key" ON "transactions"("fingerprint_hash");
CREATE INDEX "transactions_user_id_occurred_at_idx" ON "transactions"("user_id", "occurred_at" DESC);
CREATE INDEX "transactions_user_id_provider_occurred_at_idx" ON "transactions"("user_id", "provider", "occurred_at" DESC);
CREATE INDEX "transactions_user_id_direction_occurred_at_idx" ON "transactions"("user_id", "direction", "occurred_at" DESC);
CREATE INDEX "transactions_user_id_category_idx" ON "transactions"("user_id", "category");

ALTER TABLE "accounts" ADD CONSTRAINT "accounts_user_id_fkey"
    FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "transactions" ADD CONSTRAINT "transactions_user_id_fkey"
    FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "transactions" ADD CONSTRAINT "transactions_account_id_fkey"
    FOREIGN KEY ("account_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

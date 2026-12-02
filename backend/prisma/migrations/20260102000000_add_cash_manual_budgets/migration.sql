-- Non-destructive additive migration: CASH provider, MANUAL channel, and monthly category budgets
ALTER TYPE "Provider" ADD VALUE IF NOT EXISTS 'CASH';
ALTER TYPE "SourceChannel" ADD VALUE IF NOT EXISTS 'MANUAL';

CREATE TABLE IF NOT EXISTS "budgets" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "category" TEXT NOT NULL,
    "monthly_limit" DECIMAL(14,4) NOT NULL,
    "month" VARCHAR(7) NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "budgets_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "budgets_user_id_category_month_key"
    ON "budgets"("user_id", "category", "month");
CREATE INDEX IF NOT EXISTS "budgets_user_id_month_idx"
    ON "budgets"("user_id", "month");

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'budgets_user_id_fkey'
    ) THEN
        ALTER TABLE "budgets" ADD CONSTRAINT "budgets_user_id_fkey"
            FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
    END IF;
END $$;

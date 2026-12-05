import { neon } from "@neondatabase/serverless"

let schemaPromise: Promise<void> | undefined

function databaseURL(): string {
  const value = process.env.DATABASE_URL ?? process.env.POSTGRES_URL
  if (!value) throw new Error("DATABASE_URL is not configured")
  return value
}

export function database() {
  return neon(databaseURL())
}

export async function ensurePurchaseSchema(): Promise<void> {
  schemaPromise ??= createSchema()
  return schemaPromise
}

async function createSchema(): Promise<void> {
  const sql = database()
  await sql.transaction([
    sql`
      CREATE TABLE IF NOT EXISTS credit_purchases (
        transaction_id TEXT PRIMARY KEY,
        app_account_token UUID NOT NULL,
        product_id TEXT NOT NULL,
        environment TEXT NOT NULL,
        purchased_at TIMESTAMPTZ NOT NULL,
        credits_remaining INTEGER NOT NULL CHECK (credits_remaining >= 0),
        redos_remaining INTEGER NOT NULL CHECK (redos_remaining >= 0),
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )
    `,
    sql`
      CREATE INDEX IF NOT EXISTS credit_purchases_account_index
      ON credit_purchases (app_account_token, purchased_at, transaction_id)
    `,
    sql`
      CREATE TABLE IF NOT EXISTS generation_spends (
        generation_id UUID PRIMARY KEY,
        app_account_token UUID NOT NULL,
        purchase_transaction_id TEXT NOT NULL REFERENCES credit_purchases(transaction_id),
        spend_kind TEXT NOT NULL CHECK (spend_kind IN ('credit', 'redo')),
        refunded_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )
    `,
    sql`
      CREATE OR REPLACE FUNCTION live_photo_authorize_generation(
        requested_generation_id UUID,
        requested_account_token UUID,
        requested_spend_kind TEXT
      ) RETURNS TEXT AS $$
      DECLARE
        selected_transaction_id TEXT;
        inserted_generation_id UUID;
      BEGIN
        SELECT transaction_id INTO selected_transaction_id
        FROM credit_purchases
        WHERE app_account_token = requested_account_token
          AND CASE
            WHEN requested_spend_kind = 'redo' THEN redos_remaining > 0
            ELSE credits_remaining > 0
          END
        ORDER BY purchased_at, transaction_id
        LIMIT 1
        FOR UPDATE;

        IF selected_transaction_id IS NULL THEN
          RETURN 'insufficient';
        END IF;

        INSERT INTO generation_spends (
          generation_id,
          app_account_token,
          purchase_transaction_id,
          spend_kind
        ) VALUES (
          requested_generation_id,
          requested_account_token,
          selected_transaction_id,
          requested_spend_kind
        )
        ON CONFLICT (generation_id) DO NOTHING
        RETURNING generation_id INTO inserted_generation_id;

        IF inserted_generation_id IS NULL THEN
          RETURN 'duplicate';
        END IF;

        UPDATE credit_purchases
        SET
          credits_remaining = credits_remaining - CASE WHEN requested_spend_kind = 'credit' THEN 1 ELSE 0 END,
          redos_remaining = redos_remaining - CASE WHEN requested_spend_kind = 'redo' THEN 1 ELSE 0 END
        WHERE transaction_id = selected_transaction_id;

        RETURN 'authorized';
      END;
      $$ LANGUAGE plpgsql
    `,
  ])
}

import {
  Environment,
  SignedDataVerifier,
  Type,
  type JWSTransactionDecodedPayload,
} from "@apple/app-store-server-library"
import { readFileSync } from "node:fs"
import { join } from "node:path"

import type { WalletBalance } from "./contracts.ts"
import { database, ensurePurchaseSchema } from "./database.ts"

const BUNDLE_ID = "com.zachsents.LivePhotoAI"
const PRODUCT_ID = "com.zachsents.LivePhotoAI.credits3"
const ROOT_CERTIFICATE_NAMES = [
  "AppleIncRootCertificate.cer",
  "AppleRootCA-G2.cer",
  "AppleRootCA-G3.cer",
]

type SpendKind = "credit" | "redo"

export class InsufficientCreditsError extends Error {}

export async function redeemPurchase(
  accountToken: string,
  signedTransaction: string,
): Promise<WalletBalance> {
  const transaction = await verifyTransaction(signedTransaction)
  if (
    !transaction.transactionId ||
    !transaction.purchaseDate ||
    transaction.productId !== PRODUCT_ID ||
    transaction.type !== Type.CONSUMABLE ||
    transaction.appAccountToken?.toLowerCase() !== accountToken.toLowerCase() ||
    transaction.revocationDate
  ) {
    throw new Error("The App Store purchase is not valid for this wallet")
  }

  await ensurePurchaseSchema()
  const sql = database()
  const quantity = transaction.quantity ?? 1
  await sql`
    INSERT INTO credit_purchases (
      transaction_id,
      app_account_token,
      product_id,
      environment,
      purchased_at,
      credits_remaining,
      redos_remaining
    ) VALUES (
      ${transaction.transactionId},
      ${accountToken},
      ${PRODUCT_ID},
      ${transaction.environment ?? "Unknown"},
      ${new Date(transaction.purchaseDate)},
      ${3 * quantity},
      ${quantity}
    )
    ON CONFLICT (transaction_id) DO NOTHING
  `
  return getWalletBalance(accountToken)
}

export async function getWalletBalance(
  accountToken: string,
): Promise<WalletBalance> {
  await ensurePurchaseSchema()
  const sql = database()
  const [row] = await sql`
    SELECT
      COALESCE(SUM(credits_remaining), 0)::INTEGER AS credits,
      COALESCE(SUM(redos_remaining), 0)::INTEGER AS redos
    FROM credit_purchases
    WHERE app_account_token = ${accountToken}
  `
  return { credits: Number(row?.credits ?? 0), redos: Number(row?.redos ?? 0) }
}

export async function authorizeGeneration(
  generationId: string,
  accountToken: string,
  spendKind: SpendKind,
): Promise<void> {
  if (process.env.ALLOW_UNVERIFIED_PURCHASES === "true") return

  await ensurePurchaseSchema()
  const sql = database()
  const [row] = await sql`
    SELECT live_photo_authorize_generation(
      ${generationId},
      ${accountToken},
      ${spendKind}
    ) AS status
  `

  if (row?.status === "insufficient") {
    throw new InsufficientCreditsError("No credits remain")
  }
  if (row?.status !== "authorized") {
    throw new Error("That generation identifier was already used")
  }
}

export async function refundGeneration(generationId: string): Promise<void> {
  if (process.env.ALLOW_UNVERIFIED_PURCHASES === "true") return

  await ensurePurchaseSchema()
  const sql = database()
  await sql`
    WITH marked AS (
      UPDATE generation_spends
      SET refunded_at = NOW()
      WHERE generation_id = ${generationId}
        AND refunded_at IS NULL
      RETURNING purchase_transaction_id, spend_kind
    )
    UPDATE credit_purchases AS purchase
    SET
      credits_remaining = credits_remaining + CASE WHEN marked.spend_kind = 'credit' THEN 1 ELSE 0 END,
      redos_remaining = redos_remaining + CASE WHEN marked.spend_kind = 'redo' THEN 1 ELSE 0 END
    FROM marked
    WHERE purchase.transaction_id = marked.purchase_transaction_id
  `
}

async function verifyTransaction(
  signedTransaction: string,
): Promise<JWSTransactionDecodedPayload> {
  const environment = transactionEnvironment(signedTransaction)
  if (![Environment.SANDBOX, Environment.PRODUCTION].includes(environment)) {
    throw new Error(
      "Only App Store sandbox and production purchases are accepted",
    )
  }

  const appAppleId =
    environment === Environment.PRODUCTION
      ? Number.parseInt(process.env.APP_APPLE_ID ?? "", 10)
      : undefined
  if (
    environment === Environment.PRODUCTION &&
    !Number.isSafeInteger(appAppleId)
  ) {
    throw new Error("APP_APPLE_ID is not configured")
  }

  const roots = ROOT_CERTIFICATE_NAMES.map((name) =>
    readFileSync(
      join(process.cwd(), "server", "apple-root-certificates", name),
    ),
  )
  const verifier = new SignedDataVerifier(
    roots,
    true,
    environment,
    BUNDLE_ID,
    appAppleId,
  )
  return verifier.verifyAndDecodeTransaction(signedTransaction)
}

function transactionEnvironment(signedTransaction: string): Environment {
  try {
    const [, payload] = signedTransaction.split(".")
    if (!payload) throw new Error("Missing transaction payload")
    const decoded = JSON.parse(
      Buffer.from(payload, "base64url").toString("utf8"),
    ) as {
      environment?: string
    }
    return decoded.environment as Environment
  } catch {
    throw new Error("The App Store purchase could not be read")
  }
}

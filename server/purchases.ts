export async function authorizeGeneration(
  signedTransaction?: string,
): Promise<void> {
  if (process.env.ALLOW_UNVERIFIED_PURCHASES === "true") return
  if (!signedTransaction)
    throw new Error("A verified StoreKit purchase is required")

  // Before production launch: verify this StoreKit 2 JWS with Apple's
  // SignedDataVerifier, then atomically redeem one credit in a durable ledger
  // keyed by transactionId. Refuse for now so a copied transaction cannot
  // create unlimited Google spend.
  throw new Error("StoreKit server credit redemption is not configured")
}

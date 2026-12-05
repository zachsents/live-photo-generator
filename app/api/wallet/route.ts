import { z } from "zod"

import { walletRedeemRequestSchema } from "../../../server/contracts.ts"
import { getWalletBalance, redeemPurchase } from "../../../server/purchases.ts"

const walletQuerySchema = z.object({ accountToken: z.uuid() })

export async function GET(request: Request): Promise<Response> {
  try {
    const input = walletQuerySchema.parse(
      Object.fromEntries(new URL(request.url).searchParams),
    )
    return Response.json(await getWalletBalance(input.accountToken))
  } catch (error) {
    const message = error instanceof Error ? error.message : "Invalid request"
    return Response.json({ error: message }, { status: 400 })
  }
}

export async function POST(request: Request): Promise<Response> {
  try {
    const input = walletRedeemRequestSchema.parse(await request.json())
    return Response.json(
      await redeemPurchase(input.accountToken, input.signedTransaction),
    )
  } catch (error) {
    const message = error instanceof Error ? error.message : "Invalid request"
    return Response.json({ error: message }, { status: 400 })
  }
}

import { z } from "zod"

export const generationRequestSchema = z.object({
  accountToken: z.uuid(),
  editPrompt: z.string().trim().max(1_000).optional(),
  generationId: z.uuid(),
  imageBase64: z.string().min(100).max(3_100_000),
  mimeType: z.enum(["image/jpeg", "image/png", "image/heic"]),
  motionPrompt: z.string().trim().max(1_000).optional(),
  orientation: z.enum(["portrait", "landscape"]),
  spendKind: z.enum(["credit", "redo"]),
})

export const walletRedeemRequestSchema = z.object({
  accountToken: z.uuid(),
  signedTransaction: z.string().trim().min(100),
})

export type GenerationRequest = z.infer<typeof generationRequestSchema>

export type WalletBalance = {
  credits: number
  redos: number
}

export type GenerationResult = {
  stillBase64: string
  stillMimeType: string
  videoToken: string
}

import { z } from "zod"

export const generationRequestSchema = z.object({
  editPrompt: z.string().trim().max(1_000).optional(),
  imageBase64: z.string().min(100).max(4_000_000),
  mimeType: z.enum(["image/jpeg", "image/png", "image/heic"]),
  motionPrompt: z.string().trim().max(1_000).optional(),
  orientation: z.enum(["portrait", "landscape"]),
  signedTransaction: z.string().trim().optional(),
})

export type GenerationRequest = z.infer<typeof generationRequestSchema>

export type GenerationResult = {
  stillBase64: string
  stillMimeType: string
  videoToken: string
}

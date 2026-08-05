import { start } from "workflow/api"

import { generationRequestSchema } from "../../../server/contracts.ts"
import { authorizeGeneration } from "../../../server/purchases.ts"
import { generateLivePhoto } from "../../../workflows/generate-live-photo.ts"

export async function POST(request: Request): Promise<Response> {
  try {
    const input = generationRequestSchema.parse(await request.json())
    await authorizeGeneration(input.signedTransaction)
    const run = await start(generateLivePhoto, [input])
    return Response.json({ runId: run.runId }, { status: 202 })
  } catch (error) {
    const message = error instanceof Error ? error.message : "Invalid request"
    return Response.json({ error: message }, { status: 400 })
  }
}

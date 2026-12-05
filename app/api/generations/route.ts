import { start } from "workflow/api"
import { ZodError } from "zod"

import { generationRequestSchema } from "../../../server/contracts.ts"
import {
  authorizeGeneration,
  InsufficientCreditsError,
  refundGeneration,
} from "../../../server/purchases.ts"
import { generateLivePhoto } from "../../../workflows/generate-live-photo.ts"

export async function POST(request: Request): Promise<Response> {
  try {
    const input = generationRequestSchema.parse(await request.json())
    await authorizeGeneration(
      input.generationId,
      input.accountToken,
      input.spendKind,
    )
    try {
      const run = await start(generateLivePhoto, [input])
      return Response.json({ runId: run.runId }, { status: 202 })
    } catch (error) {
      await refundGeneration(input.generationId)
      throw error
    }
  } catch (error) {
    if (error instanceof InsufficientCreditsError) {
      return Response.json({ error: "No credits remain" }, { status: 402 })
    }
    if (error instanceof ZodError || error instanceof SyntaxError) {
      return Response.json(
        {
          error:
            "The photo upload was invalid. Choose the photo again and retry.",
        },
        { status: 400 },
      )
    }

    console.error("Could not start generation", error)
    return Response.json(
      { error: "The generation could not be started. Please try again." },
      { status: 500 },
    )
  }
}

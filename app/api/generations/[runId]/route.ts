import { getRun } from "workflow/api"
import { WorkflowRunFailedError } from "workflow/internal/errors"

type Context = { params: Promise<{ runId: string }> }

export async function GET(
  _request: Request,
  context: Context,
): Promise<Response> {
  const { runId } = await context.params
  const run = getRun(runId)
  if (!(await run.exists)) {
    return Response.json({ error: "Generation not found" }, { status: 404 })
  }

  const status = await run.status
  if (status === "completed") {
    return Response.json({ result: await run.returnValue, status })
  }
  if (status === "failed") {
    let failure: unknown
    try {
      await run.returnValue
    } catch (error) {
      failure = WorkflowRunFailedError.is(error) ? error.cause : error
    }
    console.error("Generation workflow failed", { failure, runId })
    return Response.json({ error: publicFailureMessage(failure), status })
  }
  if (status === "cancelled") {
    return Response.json({
      error: "The animation was cancelled. Please try again.",
      status,
    })
  }
  return Response.json({ status })
}

function publicFailureMessage(error: unknown): string {
  const message =
    error instanceof Error ? error.message : typeof error === "string" ? error : ""
  if (/safety|filter|policy|responsible ai/i.test(message)) {
    return "This photo or prompt was blocked by the safety filter. Try a different photo or wording."
  }
  if (/quota|resource exhausted|capacity|429|rate limit/i.test(message)) {
    return "The generation service is busy. Please try again shortly."
  }
  if (
    /invalid argument|unsupported|image dimensions|aspect ratio/i.test(message)
  ) {
    return "This photo could not be animated. Try a different photo."
  }
  return "The animation could not be completed. Please try again."
}

import { getRun } from "workflow/api"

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
  return Response.json({ status })
}

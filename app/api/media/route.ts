import { readMediaToken } from "../../../server/media-token.ts"

export async function GET(request: Request): Promise<Response> {
  try {
    const token = new URL(request.url).searchParams.get("token")
    if (!token) throw new Error("Missing media token")
    const { uri } = readMediaToken(token)
    const apiKey = process.env.GEMINI_API_KEY
    if (!apiKey) throw new Error("GEMINI_API_KEY is not configured")

    const upstream = await fetch(uri, {
      headers: { "x-goog-api-key": apiKey },
      redirect: "follow",
    })
    if (!upstream.ok || !upstream.body) {
      throw new Error(`Google video download failed (${upstream.status})`)
    }
    return new Response(upstream.body, {
      headers: {
        "Cache-Control": "private, no-store",
        "Content-Disposition": "attachment; filename=live-photo.mp4",
        "Content-Type": upstream.headers.get("content-type") ?? "video/mp4",
      },
    })
  } catch (error) {
    const message = error instanceof Error ? error.message : "Download failed"
    return Response.json({ error: message }, { status: 400 })
  }
}

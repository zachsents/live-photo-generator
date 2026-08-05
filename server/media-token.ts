import { createHmac, timingSafeEqual } from "node:crypto"

type MediaPayload = { expiresAt: number; uri: string }

function secret(): string {
  const value = process.env.MEDIA_SIGNING_SECRET
  if (!value) throw new Error("MEDIA_SIGNING_SECRET is not configured")
  return value
}

function signature(payload: string): string {
  return createHmac("sha256", secret()).update(payload).digest("base64url")
}

export function createMediaToken(uri: string): string {
  const value: MediaPayload = {
    expiresAt: Date.now() + 30 * 60_000,
    uri,
  }
  const payload = Buffer.from(JSON.stringify(value)).toString("base64url")
  return `${payload}.${signature(payload)}`
}

export function readMediaToken(token: string): MediaPayload {
  const [payload, suppliedSignature] = token.split(".")
  if (!payload || !suppliedSignature) throw new Error("Malformed media token")

  const expected = Buffer.from(signature(payload))
  const supplied = Buffer.from(suppliedSignature)
  if (
    expected.length !== supplied.length ||
    !timingSafeEqual(expected, supplied)
  ) {
    throw new Error("Invalid media token")
  }

  const decoded = JSON.parse(
    Buffer.from(payload, "base64url").toString("utf8"),
  ) as MediaPayload
  if (decoded.expiresAt < Date.now()) throw new Error("Media token expired")
  if (!decoded.uri.startsWith("https://")) throw new Error("Invalid media URI")
  return decoded
}

import { GoogleGenAI } from "@google/genai"
import { FatalError, sleep } from "workflow"

import type {
  GenerationRequest,
  GenerationResult,
} from "../server/contracts.ts"
import { createMediaToken } from "../server/media-token.ts"
import { refundGeneration } from "../server/purchases.ts"

const IMAGE_MODEL = "gemini-3.1-flash-image"
const VIDEO_MODEL = "veo-3.1-fast-generate-preview"
const DEFAULT_MOTION_PROMPT =
  "Animate this exact photograph into a realistic Live Photo. Preserve the subject's identity, composition, lighting, clothing, and framing. Begin exactly from the supplied image. Add only subtle natural motion appropriate to the scene: a blink, breathing, gentle hair or fabric movement, and small background motion. Keep the camera nearly still. One continuous shot, no cuts, no added objects, no text, no speech, and no dramatic movement."

type WorkingImage = { data: string; mimeType: string }
type VideoPoll = { done: false } | { done: true; uri: string }

function aiClient(): GoogleGenAI {
  const apiKey = process.env.GEMINI_API_KEY
  if (!apiKey) throw new FatalError("GEMINI_API_KEY is not configured")
  return new GoogleGenAI({ apiKey })
}

async function editImage(
  image: WorkingImage,
  prompt: string,
): Promise<WorkingImage> {
  "use step"

  const response = await aiClient().interactions.create({
    input: [
      {
        text: `Edit the supplied photograph according to this instruction: ${prompt}. Preserve the person's identity and recognizable facial features. Preserve the original framing and aspect ratio. Return one photorealistic image only.`,
        type: "text",
      },
      { data: image.data, mime_type: image.mimeType, type: "image" },
    ],
    model: IMAGE_MODEL,
    response_format: {
      image_size: "2K",
      mime_type: "image/jpeg",
      type: "image",
    },
  })
  const output = response.output_image
  if (!output?.data)
    throw new FatalError("Gemini did not return an edited image")
  return { data: output.data, mimeType: output.mime_type ?? "image/jpeg" }
}

async function startVideo(
  image: WorkingImage,
  orientation: GenerationRequest["orientation"],
  motionPrompt?: string,
): Promise<string> {
  "use step"

  const operation = await aiClient().models.generateVideos({
    config: {
      aspectRatio: orientation === "portrait" ? "9:16" : "16:9",
      durationSeconds: 4,
      numberOfVideos: 1,
      resolution: "720p",
    },
    model: VIDEO_MODEL,
    source: {
      image: { imageBytes: image.data, mimeType: image.mimeType },
      prompt: motionPrompt?.trim() || DEFAULT_MOTION_PROMPT,
    },
  })
  if (!operation.name)
    throw new FatalError("The video service did not return an operation ID")
  return operation.name
}

async function pollVideo(operationName: string): Promise<VideoPoll> {
  "use step"

  const apiKey = process.env.GEMINI_API_KEY
  if (!apiKey) throw new FatalError("GEMINI_API_KEY is not configured")
  const response = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/${operationName}`,
    { headers: { "x-goog-api-key": apiKey } },
  )
  if (!response.ok) {
    throw new Error(`Video status request failed (${response.status})`)
  }
  const operation = (await response.json()) as {
    done?: boolean
    error?: { message?: string }
    response?: {
      generateVideoResponse?: {
        generatedSamples?: Array<{ video?: { uri?: string } }>
        raiMediaFilteredReasons?: string[]
      }
    }
  }
  if (!operation.done) return { done: false }
  if (operation.error?.message) {
    throw new FatalError(operation.error.message)
  }

  const generated = operation.response?.generateVideoResponse
  const filteredReason = generated?.raiMediaFilteredReasons?.join("; ")
  const uri = generated?.generatedSamples?.[0]?.video?.uri
  if (!uri) {
    throw new FatalError(
      filteredReason || "The video service completed without a video",
    )
  }
  return { done: true, uri }
}

async function signVideo(uri: string): Promise<string> {
  "use step"
  return createMediaToken(uri)
}

async function refundFailedGeneration(generationId: string): Promise<void> {
  "use step"
  await refundGeneration(generationId)
}

export async function generateLivePhoto(
  request: GenerationRequest,
): Promise<GenerationResult> {
  "use workflow"

  try {
    let image: WorkingImage = {
      data: request.imageBase64,
      mimeType: request.mimeType,
    }
    if (request.editPrompt) image = await editImage(image, request.editPrompt)

    const operationName = await startVideo(
      image,
      request.orientation,
      request.motionPrompt,
    )
    let video = await pollVideo(operationName)
    while (!video.done) {
      await sleep("10s")
      video = await pollVideo(operationName)
    }

    return {
      stillBase64: image.data,
      stillMimeType: image.mimeType,
      videoToken: await signVideo(video.uri),
    }
  } catch (error) {
    await refundFailedGeneration(request.generationId)
    throw error
  }
}

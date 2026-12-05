import { GoogleGenAI } from "@google/genai"
import { cp, mkdir, mkdtemp, readdir, rm } from "node:fs/promises"
import { tmpdir } from "node:os"
import { basename, dirname, extname, join, resolve } from "node:path"
import { parseArgs } from "node:util"
import { z } from "zod"

import { readApiKey } from "./keychain.ts"

const DEFAULT_MODEL = "veo-3.1-fast-generate-preview"
const DEFAULT_PROMPT =
  "Animate this exact photograph into a realistic Live Photo. Preserve the subject, identity, composition, lighting, and framing. Add only subtle natural motion appropriate to the scene. Begin exactly from the supplied photograph. Keep the camera nearly still. Use one continuous shot with no cuts, no added objects, no text, and no speech. Add only natural ambient sound."

const optionsSchema = z.object({
  aspect: z.enum(["auto", "landscape", "portrait"]),
  dryRun: z.boolean(),
  imagePath: z.string().min(1),
  model: z.string().min(1),
  outputDirectory: z.string().min(1).optional(),
  prompt: z.string().min(1),
})

type CommandResult = {
  stderr: string
  stdout: string
}

function printUsage(): void {
  console.log(`Usage:
  bun run start -- <photo> [options]

Options:
  --aspect <mode>      auto, portrait, or landscape (default: auto)
  --dry-run            Show the selected settings without generating video
  --prompt <text>       Motion direction for the video
  --output <directory>  Output directory (default: beside the photo)
  --model <id>          Video model (default: ${DEFAULT_MODEL})
  --help                Show this help

Example:
  bun run start -- ~/Pictures/dog.jpg --prompt "The dog blinks and gently wags its tail; the camera stays still."`)
}

function parseOptions() {
  const { positionals, values } = parseArgs({
    allowPositionals: true,
    args: Bun.argv.slice(2),
    options: {
      aspect: { type: "string" },
      "dry-run": { type: "boolean" },
      help: { short: "h", type: "boolean" },
      model: { type: "string" },
      output: { short: "o", type: "string" },
      prompt: { short: "p", type: "string" },
    },
    strict: true,
  })

  if (values.help) {
    printUsage()
    process.exit(0)
  }

  return optionsSchema.parse({
    aspect: values.aspect ?? "auto",
    dryRun: values["dry-run"] ?? false,
    imagePath: positionals[0],
    model: values.model ?? DEFAULT_MODEL,
    outputDirectory: values.output,
    prompt: values.prompt ?? DEFAULT_PROMPT,
  })
}

async function run(command: string[], cwd?: string): Promise<CommandResult> {
  const process = Bun.spawn(command, {
    cwd,
    stderr: "pipe",
    stdout: "pipe",
  })
  const [exitCode, stderr, stdout] = await Promise.all([
    process.exited,
    new Response(process.stderr).text(),
    new Response(process.stdout).text(),
  ])

  if (exitCode !== 0) {
    throw new Error(
      `${command[0]} failed (${exitCode}): ${stderr.trim() || stdout.trim()}`,
    )
  }

  return { stderr, stdout }
}

async function ensureMacDependencies(): Promise<void> {
  if (process.platform !== "darwin") {
    throw new Error("Live Photo packaging currently requires macOS.")
  }

  for (const command of ["ffmpeg", "sips", "uv"]) {
    const result = Bun.spawnSync(["which", command], {
      stderr: "ignore",
      stdout: "ignore",
    })

    if (result.exitCode !== 0) {
      const installHint =
        command === "sips"
          ? "sips ships with macOS."
          : `Install it with \`brew install ${command}\`.`
      throw new Error(`Missing required command: ${command}. ${installHint}`)
    }
  }
}

async function readImageDimensions(
  imagePath: string,
): Promise<{ height: number; width: number }> {
  const { stdout } = await run([
    "sips",
    "-g",
    "pixelWidth",
    "-g",
    "pixelHeight",
    imagePath,
  ])
  const width = Number(stdout.match(/pixelWidth:\s+(\d+)/)?.[1])
  const height = Number(stdout.match(/pixelHeight:\s+(\d+)/)?.[1])

  if (!width || !height) {
    throw new Error(`Could not read the image dimensions for ${imagePath}.`)
  }

  return { height, width }
}

async function generateVideo(options: {
  apiKey: string
  aspectRatio: "16:9" | "9:16"
  imagePath: string
  model: string
  outputPath: string
  prompt: string
}): Promise<void> {
  const ai = new GoogleGenAI({ apiKey: options.apiKey })
  const imageBytes = Buffer.from(
    await Bun.file(options.imagePath).arrayBuffer(),
  ).toString("base64")

  console.log(
    `Generating a 4-second ${options.aspectRatio} clip with ${options.model}…`,
  )
  let operation = await ai.models.generateVideos({
    config: {
      aspectRatio: options.aspectRatio,
      durationSeconds: 4,
      numberOfVideos: 1,
      resolution: "720p",
    },
    model: options.model,
    source: {
      image: { imageBytes, mimeType: "image/jpeg" },
      prompt: options.prompt,
    },
  })

  while (!operation.done) {
    console.log("The video is still rendering…")
    await Bun.sleep(10_000)
    operation = await ai.operations.getVideosOperation({ operation })
  }

  const video = operation.response?.generatedVideos?.[0]?.video
  if (!video) {
    const filteredReasons =
      operation.response?.raiMediaFilteredReasons?.join("; ")
    throw new Error(
      filteredReasons
        ? `The video service did not return a video: ${filteredReasons}`
        : "The video service finished without returning a video.",
    )
  }

  await ai.files.download({ downloadPath: options.outputPath, file: video })
}

async function packageLivePhoto(options: {
  imagePath: string
  outputDirectory: string
  rawVideoPath: string
  stem: string
  targetAspectRatio: number
  temporaryDirectory: string
}): Promise<string> {
  const movPath = join(options.temporaryDirectory, `${options.stem}.mov`)
  const cropFilter = `crop=w='if(gt(iw/ih,${options.targetAspectRatio}),trunc(ih*${options.targetAspectRatio}/2)*2,iw)':h='if(gt(iw/ih,${options.targetAspectRatio}),ih,trunc(iw/${options.targetAspectRatio}/2)*2)':x='(iw-ow)/2':y='(ih-oh)/2'`
  await run([
    "ffmpeg",
    "-hide_banner",
    "-loglevel",
    "error",
    "-i",
    options.rawVideoPath,
    "-t",
    "3",
    "-vf",
    cropFilter,
    "-c:v",
    "libx264",
    "-pix_fmt",
    "yuv420p",
    "-c:a",
    "aac",
    "-movflags",
    "+faststart",
    "-y",
    movPath,
  ])

  await run([
    "uvx",
    "--from",
    "makelive",
    "makelive",
    "--pvt",
    "--manual",
    options.imagePath,
    movPath,
  ])

  const pvtPath = join(options.temporaryDirectory, `${options.stem}.pvt`)
  const finalPvtPath = join(options.outputDirectory, `${options.stem}.pvt`)
  await cp(pvtPath, finalPvtPath, { recursive: true })
  return finalPvtPath
}

async function main(): Promise<void> {
  const options = parseOptions()
  await ensureMacDependencies()

  const inputPath = resolve(options.imagePath)
  if (!(await Bun.file(inputPath).exists())) {
    throw new Error(`Photo not found: ${inputPath}`)
  }

  const stem = basename(inputPath, extname(inputPath)).replaceAll(
    /[^a-zA-Z0-9._-]/g,
    "-",
  )
  const outputDirectory = resolve(
    options.outputDirectory ?? join(dirname(inputPath), `${stem}-live-photo`),
  )
  const temporaryDirectory = await mkdtemp(join(tmpdir(), "live-photo-"))

  try {
    const apiImagePath = join(temporaryDirectory, `${stem}-api.jpg`)
    const livePhotoImagePath = join(temporaryDirectory, `${stem}.heic`)
    const rawVideoPath = join(temporaryDirectory, `${stem}-generated.mp4`)

    await Promise.all([
      run([
        "sips",
        "-s",
        "format",
        "jpeg",
        "-s",
        "formatOptions",
        "best",
        inputPath,
        "--out",
        apiImagePath,
      ]),
      run([
        "sips",
        "-s",
        "format",
        "heic",
        "-s",
        "formatOptions",
        "best",
        inputPath,
        "--out",
        livePhotoImagePath,
      ]),
    ])
    const { height, width } = await readImageDimensions(apiImagePath)
    const aspectRatio =
      options.aspect === "portrait"
        ? "9:16"
        : options.aspect === "landscape"
          ? "16:9"
          : height > width
            ? "9:16"
            : "16:9"

    if (options.dryRun) {
      console.log(
        `Dry run: ${width}×${height} input → ${aspectRatio}, 4 seconds, 720p, ${options.model}`,
      )
      return
    }

    await mkdir(outputDirectory, { recursive: true })
    const apiKey = await readApiKey()

    await generateVideo({
      apiKey,
      aspectRatio,
      imagePath: apiImagePath,
      model: options.model,
      outputPath: rawVideoPath,
      prompt: options.prompt,
    })

    const livePhotoPath = await packageLivePhoto({
      imagePath: livePhotoImagePath,
      outputDirectory,
      rawVideoPath,
      stem,
      targetAspectRatio: width / height,
      temporaryDirectory,
    })

    const packagedFiles = await readdir(livePhotoPath)
    if (!packagedFiles.some((file) => file.endsWith(".heic"))) {
      throw new Error("The Live Photo package is missing its HEIC still image.")
    }
    if (!packagedFiles.some((file) => file.endsWith(".mov"))) {
      throw new Error("The Live Photo package is missing its paired video.")
    }

    console.log(`\nDone: ${livePhotoPath}`)
    console.log("Double-click the .pvt package to import it into Apple Photos.")
  } finally {
    await rm(temporaryDirectory, { force: true, recursive: true })
  }
}

main().catch((error: unknown) => {
  const message = error instanceof Error ? error.message : String(error)
  const billingHint =
    /billing|paid tier|permission|quota|FAILED_PRECONDITION/i.test(message)
      ? "\nVideo generation requires a paid Google AI project. Enable billing in Google AI Studio, then try again."
      : ""
  console.error(`\nError: ${message}${billingHint}`)
  process.exitCode = 1
})

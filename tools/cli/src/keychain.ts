const KEYCHAIN_ACCOUNT = "gemini-api-key"
const KEYCHAIN_SERVICE = "com.zachsents.live-photo-generator"

export async function readApiKey(): Promise<string> {
  const environmentKey =
    Bun.env.GEMINI_API_KEY?.trim() || Bun.env.GOOGLE_API_KEY?.trim()

  if (environmentKey) return environmentKey

  const process = Bun.spawn(
    [
      "security",
      "find-generic-password",
      "-a",
      KEYCHAIN_ACCOUNT,
      "-s",
      KEYCHAIN_SERVICE,
      "-w",
    ],
    { stderr: "ignore", stdout: "pipe" },
  )
  const [exitCode, output] = await Promise.all([
    process.exited,
    new Response(process.stdout).text(),
  ])
  const key = output.trim()

  if (exitCode === 0 && key) return key

  throw new Error(
    "No Gemini API key found. Copy one from Google AI Studio, then run `bun run setup-key`.",
  )
}

export async function saveClipboardApiKey(): Promise<void> {
  const pasteProcess = Bun.spawn(["pbpaste"], {
    stderr: "pipe",
    stdout: "pipe",
  })
  const [pasteExitCode, clipboard] = await Promise.all([
    pasteProcess.exited,
    new Response(pasteProcess.stdout).text(),
  ])
  const apiKey = clipboard.trim()

  if (pasteExitCode !== 0 || !/^AIza[\w-]{30,}$/.test(apiKey)) {
    throw new Error(
      "The clipboard does not contain a Google AI Studio API key.",
    )
  }

  const keychainProcess = Bun.spawn(
    [
      "security",
      "add-generic-password",
      "-U",
      "-a",
      KEYCHAIN_ACCOUNT,
      "-s",
      KEYCHAIN_SERVICE,
      "-w",
      apiKey,
    ],
    { stderr: "pipe", stdout: "ignore" },
  )
  const [keychainExitCode, keychainError] = await Promise.all([
    keychainProcess.exited,
    new Response(keychainProcess.stderr).text(),
  ])

  if (keychainExitCode !== 0) {
    throw new Error(
      `Could not save the API key to Keychain: ${keychainError.trim()}`,
    )
  }
}

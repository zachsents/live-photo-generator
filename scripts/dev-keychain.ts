import { randomBytes } from "node:crypto"

import { readApiKey } from "../tools/cli/src/keychain.ts"

const apiKey = await readApiKey()
const child = Bun.spawn(["bun", "run", "dev"], {
  env: {
    ...process.env,
    ALLOW_UNVERIFIED_PURCHASES: "true",
    GEMINI_API_KEY: apiKey,
    MEDIA_SIGNING_SECRET: randomBytes(32).toString("hex"),
    WORKFLOW_LOCAL_BASE_URL: "http://127.0.0.1:3000",
  },
  stderr: "inherit",
  stdin: "inherit",
  stdout: "inherit",
})

process.exit(await child.exited)

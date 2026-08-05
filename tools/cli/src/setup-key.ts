import { saveClipboardApiKey } from "./keychain.ts"

await saveClipboardApiKey()
console.log("Saved the Gemini API key from your clipboard to macOS Keychain.")

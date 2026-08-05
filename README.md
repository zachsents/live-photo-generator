# Live Photo AI

A small SwiftUI iPhone app that turns a photo into an AI-animated Live Photo.
It can optionally edit the scene first (for example, “put this guy in space”),
then sends that still to Veo for subtle motion. The Google key stays on the
server.

## What is here

- `ios/LivePhotoAI`: SwiftUI app with PhotosPicker, StoreKit credits, the
  optional Gemini image pass, generation progress, and native Live Photo save.
- `app`, `server`, `workflows`: Next.js API and Vercel Workflow orchestration.
- `tools/cli`: the original macOS photo-to-`.pvt` CLI, kept as a useful tool.

The current models are `gemini-3.1-flash-image` and
`veo-3.1-fast-generate-preview`. Veo receives a fixed, conservative Live Photo
prompt unless the user opens “Direct the motion” and supplies one.

## Run the MVP locally

Requirements: Bun, Xcode with the iOS platform/runtime installed, and XcodeGen.

```sh
brew install xcodegen
bun install
bun run dev:keychain
```

`dev:keychain` reads the existing Google key from macOS Keychain, creates a
temporary media-signing secret, and enables local test generations. It does not
write or print the key.

In a second terminal:

```sh
bun run ios:generate
open ios/LivePhotoAI/LivePhotoAI.xcodeproj
```

Choose an iPhone simulator and run `LivePhotoAI`. The checked-in StoreKit
configuration provides a local consumable pack priced at $6.99. Each purchase
adds three generation credits and one redo.

For a physical iPhone, change `API_BASE_URL` in
`ios/LivePhotoAI/Resources/Info.plist` from `127.0.0.1` to the Mac's LAN address,
and select your Apple Developer team in Signing & Capabilities.

## Live Photo packaging

Veo only renders 9:16 or 16:9. The app center-crops the generated motion back to
the generated still's aspect ratio before attaching Apple's Live Photo metadata.
The still keeps its full image dimensions; the paired MOV uses the largest even
dimensions that fit inside Veo's 720p frame without stretching or letterboxing.
The finished photo/MOV pair is saved directly through PhotoKit.

## Deploy on Vercel

The server is ready for Vercel Workflow. Set these environment variables:

```text
GEMINI_API_KEY=...
MEDIA_SIGNING_SECRET=<a long random value>
ALLOW_UNVERIFIED_PURCHASES=false
```

Then deploy with Vercel and replace `API_BASE_URL` in the app with the HTTPS
deployment URL. Workflow provides durable Veo polling, retries, and job state;
the `/api/media` route proxies the completed video through a short-lived signed
token, so the Google key never reaches the phone.

### Production purchase boundary

The StoreKit UI and local credit wallet work now. Production generation is
intentionally fail-closed until `server/purchases.ts` is connected to:

1. Apple's StoreKit 2 signed-transaction verifier.
2. A durable, atomic credit ledger keyed by transaction ID and app account.

That ledger prevents one copied consumable transaction from funding unlimited
Google calls. Do not set `ALLOW_UNVERIFIED_PURCHASES=true` on a public deployment.

The real consumable product must also be created in App Store Connect with ID
`com.zachsents.LivePhotoAI.credits3` and a $6.99 US price tier.

## Checks

```sh
bun run check
bun run build
bun run ios:build
```

If Xcode reports that iOS is not installed, open Xcode → Settings → Components
and install the iOS platform/runtime first.

## Legacy macOS CLI

```sh
bun run cli -- /path/to/photo.jpg
```

The CLI still emits a `.pvt` package for importing into Apple Photos. It reads
the Google key from `GEMINI_API_KEY`, `GOOGLE_API_KEY`, or the same macOS
Keychain item used by `dev:keychain`.

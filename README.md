# Photo → AI Live Photo

This macOS CLI animates a still image with Google Veo, trims the result to a
three-second Live Photo clip, converts the still to HEIC, and packages the pair
for Apple Photos.

## Setup

Requirements: macOS, [Bun](https://bun.sh), Homebrew `ffmpeg`, and `uv`.

```sh
brew install ffmpeg uv
bun install
```

The API key is read from `GEMINI_API_KEY`, `GOOGLE_API_KEY`, or macOS Keychain.
To store a copied Google AI Studio key in Keychain:

```sh
bun run setup-key
```

API keys are never written by this project. Local `.env` files and generated
media are excluded from Git.

Veo is only available on paid Gemini API projects. The default model is
`veo-3.1-fast-generate-preview`, a good quality/speed balance.

## Run

```sh
bun run start -- /path/to/photo.jpg
```

For better motion, supply a short, specific prompt:

```sh
bun run start -- /path/to/photo.jpg \
  --prompt "The person smiles softly and blinks; leaves move in a light breeze; the camera stays still."
```

The result is written beside the input image in a `<name>-live-photo` folder as
a `.pvt` package you can double-click to import into Apple Photos. Its internal
HEIC/MOV pair is cropped to the source photo's aspect ratio, so Veo's required
canvas does not create letterboxing in the final Live Photo.

Portrait photos are detected automatically and sent to Veo at `9:16`. You can
override detection with `--aspect portrait` or `--aspect landscape`.
Use `--dry-run` to verify the selected orientation and model without making an
API request.

Run `bun run start -- --help` for all options.

## Cost and privacy

The script uploads the selected photo and prompt to Google's Gemini API. It
requests one four-second 720p clip. Check current Gemini API pricing before
running it; model names and pricing can change while Veo 3.1 remains in preview.

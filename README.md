# AI Assistant

[![CI](https://github.com/mahmoudmdhat/ai_chating_test/actions/workflows/ci.yml/badge.svg)](https://github.com/mahmoudmdhat/ai_chating_test/actions/workflows/ci.yml)

An AI chat assistant in Arabic and English: a **Flutter** app and a **.NET 10** backend that streams
Google Gemini's reply word by word. The API key never leaves the server.

<p align="center">
  <img src="docs/media/demo.gif" alt="Asking in the app: the Arabic reply types in, then a coffee logo is drawn and opened full screen" width="300">
</p>

▶️ **[One-minute demo video](docs/media/demo.mp4)**: streaming, Markdown, a drawing, on-device OCR, save as PDF.

## What to look at

| | What | Where |
|---|---|---|
| 1 | **Streaming chat** over Server-Sent Events, with Stop, Retry and history (Hive) | [`app/lib/features/chat`](app/lib/features/chat) |
| 2 | **Arabic RTL**: each bubble picks its own direction; voice (Gemini transcribes) and image questions | [`app/README.md`](app/README.md) |
| 3 | **Native code**: on-device OCR over one `MethodChannel`, Kotlin + ML Kit and Swift + Apple Vision | [`OcrHandler.kt`](app/android/app/src/main/kotlin/com/mesaco/ai_assistant/OcrHandler.kt), [`OcrPlugin.swift`](app/ios/Runner/OcrPlugin.swift) |
| 4 | **The key stays on the server**: a .NET Minimal API in front of Gemini, safe error messages | [`backend/`](backend) |
| + | Drawings as SVG (free tier, no image model), save a reply as PDF (Arabic fonts embedded) | [`docs/guides`](docs/guides) |
| + | 109 Flutter tests, 62 xUnit tests, an integration test, CI on every push | [Tests](#tests) |

## Architecture

```mermaid
flowchart LR
  subgraph App["Flutter app (Clean Architecture + Cubit)"]
    UI[ChatPage] --> Cubit[ChatCubit] --> Repo[ChatRepository]
    Repo --> Remote[SSE source]
    Repo --> Hive[(Hive history)]
    UI --> OCR["OCR channel<br/>Kotlin · Swift"]
  end
  Remote -- "POST /api/chat/stream<br/>text/event-stream" --> API[".NET 10 Minimal API<br/>holds the Gemini key"]
  API -- "streamGenerateContent (SSE)" --> Gemini[Google Gemini]
```

The backend turns Gemini's stream into small events the apps understand:

```text
data: {"type":"delta","text":"القهوة"}
data: {"type":"delta","text":" المصرية..."}
data: {"type":"done"}
```

Closing the connection (the Stop button) cancels the call to Gemini.

## Quick start

You need the [.NET 10 SDK](https://dotnet.microsoft.com/download), [Flutter](https://docs.flutter.dev/get-started/install)
3.44+, Xcode (iOS) or Android Studio (Android), and a free key from
[Google AI Studio](https://aistudio.google.com/apikey).

1. Start the backend (it listens on port `5080`):

   ```bash
   cd backend
   dotnet user-secrets set "Gemini:ApiKey" "your-key" --project src/AiAssistant.Api
   dotnet run --project src/AiAssistant.Api
   ```

2. In a second terminal, run the app on a simulator or emulator:

   ```bash
   cd app
   flutter pub get
   flutter run
   ```

The app finds the backend at `localhost:5080` (iOS simulator) or `10.0.2.2:5080` (Android emulator).
For a real phone and other options, see [`backend/README.md`](backend/README.md) and [`app/README.md`](app/README.md).

## Speed

Time to the first word, measured from the backend (10 requests, free tier, 2026-12-22):
**under 2 s in half of the requests**; the others waited 3.5 to 23 s. The wait is inside Gemini
before it answers at all: the reply itself then streams in well under a second. The app shows
typing dots while it waits, and Stop works at any time.

## Tests

| | Command | Count |
|---|---|---|
| Backend (xUnit, fake Gemini) | `cd backend && dotnet test` | 62 |
| App (unit + widget) | `cd app && flutter test` | 109 |
| App on a device (fake backend on localhost) | `cd app && flutter test integration_test -d <device>` | 1 |

GitHub Actions runs the first two, plus `dart format` and `flutter analyze`, on every push.

## How it was built

One feature at a time, each with a plan written first and a short guide after:

| Phase | Plan | Guide |
|---|---|---|
| 01 Backend: chat stream | [plan](docs/features/01-backend-chat-stream-plan.md) | [guide](docs/guides/01-backend-chat-stream-guide.md) |
| 02 App: chat | [plan](docs/features/02-app-chat-plan.md) | [guide](docs/guides/02-app-chat-guide.md) |
| 03 Voice + images | [plan](docs/features/03-voice-image-plan.md) | [guide](docs/guides/03-voice-image-guide.md) |
| 04 Native OCR | [plan](docs/features/04-native-ocr-plan.md) | [guide](docs/guides/04-native-ocr-guide.md) |
| 05 Save as PDF | [plan](docs/features/05-export-plan.md) | [guide](docs/guides/05-export-guide.md) |
| 06 SVG drawings | [plan](docs/features/06-svg-drawings-plan.md) | [guide](docs/guides/06-svg-drawings-guide.md) |
| 07 Tests + CI | [plan](docs/features/07-tests-ci-plan.md) | [guide](docs/guides/07-tests-ci-guide.md) |
| 08 Showcase | [plan](docs/features/08-showcase-plan.md) | [guide](docs/guides/08-showcase-guide.md) |

The plans and guides are in Arabic; the product vision and requirements are in
[`docs/00-product-vision.md`](docs/00-product-vision.md) and [`docs/01-srs.md`](docs/01-srs.md).

> Free tier only: don't send private data. Google may use free-tier prompts to improve its models.

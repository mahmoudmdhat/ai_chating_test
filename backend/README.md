# AI Assistant API (.NET 10)

A small ASP.NET Core Minimal API that sits between the apps (Flutter, React) and Google's Gemini API.
It streams the model's reply to the client token by token over **Server-Sent Events**, so the UI can
show text as it arrives and stop it at any time.

The Gemini API key lives **only on this server**. The apps never see it.

## Endpoints

| Method | Path | What it does |
|---|---|---|
| `GET` | `/health` | Status, model name, and whether a key is configured |
| `POST` | `/api/chat/stream` | Streams a reply as SSE |
| `POST` | `/api/transcribe` | Turns a short voice recording into text (Gemini detects the language) |

Request:

```json
{
  "messages": [
    { "role": "user", "text": "What's in this picture?", "image": { "mimeType": "image/jpeg", "base64": "..." } },
    { "role": "model", "text": "A cat on a sofa." },
    { "role": "user", "text": "اكتبلي عنها جملة بالعربي" }
  ]
}
```

Response (`text/event-stream`):

```
data: {"type":"delta","text":"قطة"}

data: {"type":"delta","text":" نايمة على الكنبة"}

data: {"type":"done"}
```

On failure you get one `{"type":"error","message":"..."}` event. The message is safe to show to users;
upstream details are never passed through. Closing the connection cancels the call to Gemini, which is
how the app's **Stop** button works.

Errors before the stream starts are plain JSON `{ "message": "..." }`:

| Status | When |
|---|---|
| `400` | Invalid request (no messages, unknown role, last message not from the user, bad image) or malformed JSON |
| `413` | Body larger than `Chat:MaxRequestBytes` |
| `415` | Body is not JSON |
| `429` | More than `Chat:RequestsPerMinute` requests from one IP |

### `/api/transcribe`

```json
{ "audio": { "mimeType": "audio/wav", "base64": "..." } }
```

Returns `200 { "text": "عايز أعمل deploy للـ backend" }`. Gemini detects Arabic, English or a mix,
keeps English words in Latin letters, and never translates or answers. No speech gives `""`.

| Status | When |
|---|---|
| `400` | No audio, unsupported mime type, bad or empty base64 |
| `413` | Audio larger than `Transcribe:MaxAudioBytes` |
| `502` | Gemini failed (safe message only) |

It shares the `chat` rate limit.

## Run it

0. Install the .NET 10 SDK (pinned by `global.json`):

   ```bash
   brew install --cask dotnet-sdk@10
   ```

1. Get a free key from [Google AI Studio](https://aistudio.google.com/apikey).
2. Give it to the server, one of two ways:

   ```bash
   # Option A: environment variable (same name Google uses)
   export GEMINI_API_KEY="your-key"

   # Option B: .NET user-secrets (stored outside the repo)
   dotnet user-secrets set "Gemini:ApiKey" "your-key" --project src/AiAssistant.Api
   ```

3. Run:

   ```bash
   dotnet run --project src/AiAssistant.Api
   # listens on http://0.0.0.0:5080
   ```

4. Try it:

   ```bash
   curl -N -X POST http://localhost:5080/api/chat/stream \
     -H "Content-Type: application/json" \
     -d '{"messages":[{"role":"user","text":"Say hi in Arabic"}]}'
   ```

From an Android emulator the server is at `http://10.0.2.2:5080`; from a real phone use your
computer's LAN IP.

## Tests

```bash
dotnet test
```

Covers the SSE parser (including skipping "thought" parts), request building with images and roles, transcription (prompt, no-speech, bad audio, limits),
key handling (header only, never in the URL), request validation, and the endpoint's SSE output and
error mapping, using a fake Gemini client.

## Configuration (`appsettings.json`)

| Key | Default | Notes |
|---|---|---|
| `Gemini:Model` | `gemini-3.5-flash-lite` | Any model your key can use. Check free-tier limits in AI Studio. |
| `Gemini:SystemPrompt` | reply in the user's language | |
| `Chat:MaxMessages` | `30` | History sent per request |
| `Chat:MaxImageBytes` | `4000000` | Per image, decoded |
| `Chat:MaxRequestBytes` | `15000000` | Whole request body. Gemini accepts about 20 MB of inline images |
| `Chat:RequestsPerMinute` | `20` | Per-IP rate limit (chat and transcribe) |
| `Transcribe:MaxAudioBytes` | `2500000` | Decoded audio. 60 s of 16 kHz mono WAV is about 1.9 MB |
| `Transcribe:Prompt` | transcribe exactly | System prompt for transcription |

## Free tier note

Google's free tier may use your prompts to improve its products. Don't send real customer data
through a free-tier key.

## Structure

```
src/AiAssistant.Api
  Program.cs                    DI, options, body limit, rate limiting, endpoints
  Chat/ChatEndpoints.cs         GET /health, POST /api/chat/stream → SSE
  Chat/ChatRequestValidator.cs
  Chat/ChatModels.cs
  Chat/ChatOptions.cs
  Transcribe/TranscribeEndpoints.cs  POST /api/transcribe → { text }
  Transcribe/TranscribeOptions.cs    size limit + transcription prompt
  Gemini/GeminiClient.cs        streamGenerateContent?alt=sse, key in header
  Gemini/GeminiRequestBuilder.cs  our messages → Gemini "contents"
  Gemini/GeminiSseParser.cs     one "data:" line → text parts (skips thoughts)
  Gemini/GeminiOptions.cs
  Gemini/GeminiException.cs     maps upstream errors to safe messages
tests/AiAssistant.Api.Tests  xUnit + WebApplicationFactory
```

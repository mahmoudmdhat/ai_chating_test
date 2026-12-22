# AI Assistant (Flutter)

Chat with an AI model that streams its answer, in Arabic or English.

- **Streaming** replies over Server-Sent Events from the [.NET backend](../backend), with **Stop** and **Retry**
- **Letter-by-letter typing** with a soft fade on the newest letters, at a calm, steady pace (Markdown stays intact)
- **Images**: attach from the camera or gallery, ask about them; full-screen viewer; images kept on the device
- **Voice**: record up to 60 s, the backend's `/api/transcribe` (Gemini) writes it as text in the field, Arabic, English or mixed, to review before sending
- **On-device OCR** ("Extract text" on a picked image), no internet: Kotlin + ML Kit on Android, Swift + Apple Vision on iOS, one `MethodChannel`
- **Markdown** replies (`flutter_markdown_plus`): bold, lists, headings, code
- **Drawings** (free, no image model): ask for a logo, icon or diagram and the model answers with SVG; the app draws it (`flutter_svg`), cleans it first (no scripts or outside links), opens it full screen and shares it as PNG
- **Save as PDF** under each finished reply: built on the device with `pdf` (Noto Naskh Arabic + Noto Sans embedded, each paragraph RTL or LTR), shared with `share_plus`
- **BLoC (Cubit)** + **Clean Architecture**: `domain` (entities, repository contract), `data` (HTTP SSE source, Hive source), `presentation` (cubit, page, widgets)
- **Hive** keeps the conversation between launches (plain maps, no codegen)
- **Arabic RTL**: Arabic and English UI (`flutter gen-l10n`, simple Modern Standard Arabic), and each bubble picks its own direction from its text
- **No API key in the app**: the backend holds the Gemini key

## Run

1. Start the backend (see [`../backend/README.md`](../backend/README.md)). It listens on port `5080`.
2. Get packages and run:

   ```bash
   flutter pub get
   flutter run
   ```

The app finds the backend at `http://10.0.2.2:5080` on the Android emulator and
`http://localhost:5080` on the iOS simulator. On a real phone, pass your computer's LAN IP:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:5080
```

Plain HTTP is allowed for development only: Android in `src/debug/AndroidManifest.xml`
(`usesCleartextTraffic`), iOS with `NSAllowsLocalNetworking` in `Info.plist`.

Permissions: microphone, camera and photos (`Info.plist`), `RECORD_AUDIO` (Android).

Minimum versions: Android 8 (`minSdk 26`), iOS 16 (the `Podfile` also raises every pod to 16).

## OCR languages

| | English | Arabic |
|---|---|---|
| iOS (Vision, `.accurate`) | ✅ | ✅ tested on iOS 27.2; not on iOS 16 (checked at run time) |
| Android (ML Kit, bundled) | ✅ | ❌ ML Kit has no Arabic model |

Channel `ai_assistant/ocr`: `recognizeText({path})` → `{text, blocks: [{text, left, top, width, height}]}`.
Code: `android/.../OcrHandler.kt`, `ios/Runner/OcrPlugin.swift`, `lib/features/ocr/`.

## Tests

```bash
flutter test
```

GitHub Actions ([`.github/workflows/ci.yml`](../.github/workflows/ci.yml)) runs `dart format`, `flutter analyze`
and `flutter test` here, and `dotnet test` for the backend, on every push.

The integration test needs a simulator or a device, so it runs locally only:

```bash
flutter test integration_test -d "iPhone 18 Pro"
```

- `integration_test/chat_flow_test.dart`: the whole path on a device: screen → cubit → HTTP + SSE → a fake backend (`HttpServer` on localhost) → reply saved in Hive
- `chat_page_test.dart`: the chat screen as a whole: send, Stop (button gone within 300 ms, text kept), error → Retry
- `chat_cubit_test.dart`: streaming into one reply, error → retry, stop keeps partial text and cancels the request, no `StateError` after `close()` (mocktail)
- `chat_remote_data_source_test.dart`: SSE with Arabic split across chunks, error events, HTTP status → failure, abort (http `MockClient`)
- `chat_local_data_source_test.dart`: Hive round trip, an interrupted reply comes back as "stopped", broken rows skipped
- `sse_parser_test.dart`: `data:` lines → events
- `image_history_test.dart`: images in the history within a size budget, `ImageStore`
- `voice_cubit_test.dart`: record → transcribe → text, too short / too quiet, mic denied, no emit after close
- `transcribe_remote_data_source_test.dart`: 200 → text, errors → `ChatFailure`
- `message_bubble_image_test.dart`: image-only bubble, tap opens the viewer
- `ocr/`: channel map ↔ `RecognizedText`, errors → `OcrException`, `OcrCubit` (text, no text, failed, stale result dropped, no emit after close), the extract button and text landing in the field
- `export/`: script runs and bracket mirroring, Markdown → PDF blocks and direction, a real `%PDF` file, `ExportCubit` (busy, failure, no emit after close); `reply_actions_test.dart`: buttons only under finished replies
- `drawing/`: SVG cleaning, drawing markers while typing, drawing in the bubble and full screen, PNG, drawings inside the PDF
- `streaming_markdown_test.dart`: typing out, bold kept while fading, no fade inside code, reduced motion

## Structure

```text
lib/
  main.dart                      Hive init, wiring
  app.dart                       MaterialApp (ar/en, RTL, light/dark), keyboard "Done" bar
  core/                          app_config (API_BASE_URL), theme, text_direction, keyboard_done_bar
  l10n/                          app_en.arb, app_ar.arb (+ generated code)
  features/chat/
    domain/                      ChatMessage, ChatFailure, ChatRepository
    data/                        SSE parser, remote + local sources, repository impl
    presentation/                ChatCubit/ChatState, ChatPage, widgets (bubble, input, streaming markdown...)
  features/ocr/                  on-device OCR over a MethodChannel
  features/drawing/              SVG drawings: clean, show, full screen, PNG
  features/export/               reply → PDF (markdown_pdf, bidi_spans, pdf_fonts), ExportCubit
assets/fonts/                    Noto fonts for PDFs (SIL OFL, see OFL.txt)
```

## Next

- Real photo-like images need a paid Gemini image model (free tier: 0 requests)
- README GIF, architecture diagram and a one-minute video (phase 08)

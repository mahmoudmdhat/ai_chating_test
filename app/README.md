# AI Assistant (Flutter)

Chat with an AI model that streams its answer, in Arabic or English.

- **Streaming** replies over Server-Sent Events from the [.NET backend](../backend), with **Stop** and **Retry**
- **Letter-by-letter typing** with a soft fade on the newest letters, at a calm, steady pace (Markdown stays intact)
- **Markdown** replies (`flutter_markdown_plus`): bold, lists, headings, code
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

Minimum versions: Android 8 (`minSdk 26`), iOS 16 (the `Podfile` also raises every pod to 16).

## Tests

```bash
flutter test
```

- `chat_cubit_test.dart`: streaming into one reply, error → retry, stop keeps partial text and cancels the request, no `StateError` after `close()` (mocktail)
- `chat_remote_data_source_test.dart`: SSE with Arabic split across chunks, error events, HTTP status → failure, abort (http `MockClient`)
- `chat_local_data_source_test.dart`: Hive round trip, an interrupted reply comes back as "stopped", broken rows skipped
- `sse_parser_test.dart`: `data:` lines → events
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
```

## Next

- Voice input (speech_to_text, ar-EG / en-US) and image questions (image_picker → `image` field the backend already accepts)
- On-device OCR through a platform channel: ML Kit (Kotlin) and Apple Vision (Swift)
- Widget and integration tests, GitHub Actions running `dotnet test` and `flutter test`

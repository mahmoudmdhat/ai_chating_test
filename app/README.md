# AI Assistant (Flutter)

Chat with an AI model that streams its answer word by word, in Arabic or English.

- **Streaming** replies over Server-Sent Events from the [.NET backend](../backend), with **Stop** and **Retry**
- **BLoC (Cubit)** + **Clean Architecture**: `domain` (entities, repository contract), `data` (HTTP SSE source, Hive source), `presentation` (cubit, page, widgets)
- **Hive** keeps the conversation between launches (plain maps, no codegen)
- **Arabic RTL**: Arabic locale first, and each bubble picks its own direction from its text
- **No API key in the app**: the backend holds the Gemini key

## Run

1. Start the backend (see `../backend/README.md`).
2. This folder holds `lib/` and `test/` only. Generate the platform folders once:

   ```bash
   flutter create . --project-name ai_assistant --platforms android,ios
   flutter pub get
   ```

3. Android talks to the backend over plain HTTP during development. In
   `android/app/src/main/AndroidManifest.xml`, add
   `<uses-permission android:name="android.permission.INTERNET"/>` and
   `android:usesCleartextTraffic="true"` on `<application>` (debug only; use HTTPS in production).
   On iOS, add an `NSAppTransportSecurity` exception for your LAN IP, or use HTTPS.

4. Run:

   ```bash
   # Android emulator → backend on your computer
   flutter run
   # Real phone → your computer's LAN IP
   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:5080
   ```

## Tests

```bash
flutter test
```

- `chat_cubit_test.dart`: streaming into one reply, error → retry, stop keeps partial text, empty input ignored (bloc_test + mocktail)
- `chat_remote_data_source_test.dart`: SSE parsing with Arabic text, error events, HTTP 400 messages (http `MockClient`)

## Structure

```
lib/
  main.dart                      Hive init, wiring, MaterialApp (ar/en, RTL)
  core/app_config.dart           API_BASE_URL via --dart-define
  features/chat/
    domain/                      ChatMessage, ChatRepository
    data/                        SSE parser, remote + local sources, repository impl
    presentation/                ChatCubit/ChatState, ChatPage, MessageBubble, ChatInput
```

## Next

- Voice input (speech_to_text, ar-EG / en-US) and image questions (image_picker → `image` field the backend already accepts)
- On-device OCR through a platform channel: ML Kit (Kotlin) and Apple Vision (Swift)
- GitHub Actions running `dotnet test` and `flutter test`

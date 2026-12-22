# AI Assistant

[![CI](https://github.com/mahmoudmdhat/ai_chating_test/actions/workflows/ci.yml/badge.svg)](https://github.com/mahmoudmdhat/ai_chating_test/actions/workflows/ci.yml)

Portfolio project: an AI chat assistant with a .NET backend and a Flutter app (React web client coming).

| Folder | What |
|---|---|
| [`backend/`](backend) | .NET 10 Minimal API. Calls Google Gemini and streams replies over SSE. Holds the API key. |
| [`app/`](app) | Flutter app. Streaming chat with Stop/Retry, BLoC, Clean Architecture, Hive history, Arabic RTL. |

```
Flutter / React ──POST /api/chat/stream──▶ .NET API ──streamGenerateContent (SSE)──▶ Gemini
                ◀──── data: {"type":"delta"} ───────┘
```

Start with `backend/README.md`, then `app/README.md`.

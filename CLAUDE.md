# AI Assistant — project rules

Portfolio project: AI chat assistant. `.NET 10` backend (Gemini over SSE) + Flutter app. React web client later.
Read `README.md`, then `docs/00-product-vision.md` and `docs/01-srs.md` before planning anything.

## How we work (same as the Nabd project)

- **Reply in Arabic**, simply, in learning mode: explain as we go, simple diagrams (Mermaid), real code.
  Code, commands, file names and commit messages stay in English.
- **Plan first, one feature at a time.** Before editing code for a feature, write
  `docs/features/NN-<feature>-plan.md` (goal, diagram, endpoints/screens, steps with code snippets, done when)
  and get the user's OK.
- **Guide after each feature.** When a feature is finished, write a short "how we did it" guide in
  `docs/guides/NN-<feature>-guide.md` before starting the next big feature.
- Don't add packages / NuGet dependencies without asking.

## Flutter app (`app/`)

- Clean Architecture per feature: `domain/` → `data/` → `presentation/`. State with Cubit (flutter_bloc).
- **No hard-coded colors** (`Colors.white`, `Color(0x..)`). Always use theme colors.
- **Arabic copy must be natural.** Avoid "{} من {} رسائل" count strings (grammar breaks for 1, 2, 11+);
  use a label form. Avoid stacked diacritics (shadda + fatha); prefer plain wording.
- **RTL icons:** `Icons.chevron_*` / `arrow_*` mirror themselves (`matchTextDirection`). Never flip them manually.
- Each chat bubble picks its own text direction from its text.
- Before handing back UI: grep changed files for `Colors.`, read every new Arabic string, check an RTL screenshot.

## Backend (`backend/`)

- The Gemini API key lives only on the server (env var or user-secrets). Never in the repo, never in a URL.
- Errors sent to clients are safe, short messages; upstream details are never passed through.
- Add or update xUnit tests for every behavior change and run `dotnet test`.

## Docs layout

```text
docs/
  00-product-vision.md   why + for whom + what's out
  01-srs.md              features (Must / Later) + non-functional requirements
  features/              one plan per feature, written before coding
  guides/                one "how we did it" per finished feature
```

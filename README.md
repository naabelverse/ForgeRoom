# ForgeRoom

Multi-Modal AI-Assisted Interior Design Mobile Application (PSM project).

A Flutter Android app + Node.js/Express/MongoDB backend that takes a room photo,
description, dimensions, and style preference, and returns a personalized design plan
(layout, color palette, decoration ideas, real furniture product links).

## Stack

| Layer | Tech |
|---|---|
| Mobile | Flutter (Dart), Provider state management, Android API 29+ |
| Backend | Node.js + Express, MongoDB Atlas, JWT auth |
| VLM | Anthropic Claude (`claude-sonnet-5-5`, vision) for room photo analysis |
| LLM | Same Claude model for the design plan (one `ANTHROPIC_API_KEY` covers both); OpenAI `gpt-image-2` is optional, for the room render only |
| Furniture | IKEA Product Details API (Zyla API Hub) with graceful mock fallback |

## Modules (per Chapter 1)

1. **User Authentication** — register / login / session
2. **Multi-Modal Input** — photo + description + dimensions + style
3. **AI Design Engine** — VLM analyzes the photo, LLM generates the plan
4. **Furniture Product Recommendation** — retailer-API-driven product cards
5. **Design Output & Management** — save to history, share via native share sheet

## Project structure

```
forgeroom/
  backend/                    Node.js + Express API
    server.js
    models/   User.js, Design.js
    routes/   auth.js, designs.js
    middleware/ auth.js
  lib/                        Flutter app
    main.dart
    models/   user.dart, design_report.dart, furniture_product.dart
    services/ auth, vlm, llm, furniture_api, storage
    providers/ auth_notifier, design_flow_provider
    widgets/  forge_button, forge_card, ...
    screens/  splash, login, register, home, input, loading, report, history, profile
    utils/    theme, constants, animations, prompt_builder
  pubspec.yaml
  .env / .env.example
```

## Running

### 1. Backend

```bash
cd backend
cp .env.example .env       # then edit with your MongoDB URI + JWT_SECRET
npm install                # already done
npm run dev                # nodemon on :3000
# health check: http://localhost:3000/health
```

### 2. Flutter app

Requires Flutter SDK 3.19+. Then:

```bash
flutter pub get
flutter run                # Android device or emulator
```

AI keys (OpenAI, Anthropic, Zyla) live in `backend/.env`; the app reaches them
through the backend's `/api/ai` proxy, so they never ship in the app bundle.

Note: the app falls back to **mock VLM / LLM / IKEA responses** when keys are
missing, so the full UI flow works without API credentials for demos and alpha
testing.

### 3. Run on web vs Android emulator

The app auto-detects the backend host, so no config edits are needed when switching:

```bash
# Web (Chrome) — talks to http://localhost:3000
flutter run -d chrome

# Android emulator — talks to http://10.0.2.2:3000 automatically
flutter emulators --launch <emulator_id>   # or start one from Android Studio
flutter run -d emulator-5554
```

Override the auto-detected URL only for special cases by setting `API_BASE_URL` in `.env`:

- Physical device on the same Wi-Fi: `http://<your-computer-LAN-IP>:3000`
- Deployed / staging backend: `https://api.example.com`

Make sure the backend (`cd backend && npm run dev`) and MongoDB are running first.

## API endpoints

| Method | Path | Body | Auth |
|---|---|---|---|
| POST | `/api/auth/register` | `{name,email,password}` | — |
| POST | `/api/auth/login` | `{email,password}` | — |
| GET  | `/api/auth/me` | — | Bearer |
| GET  | `/api/designs` | — | Bearer |
| GET  | `/api/designs/:id` | — | Bearer |
| POST | `/api/designs` | DesignReport JSON | Bearer |
| DELETE | `/api/designs/:id` | — | Bearer |

## Special features (per PSM Chapter 1, section 1.4.2)

- Comprehensive AI-generated design report (layout / palette / decoration)
- Real-time furniture product recommendations from IKEA Malaysia
- Multi-modal input processing (photo + text + numeric + categorical)
- Save designs to per-user history (MongoDB)
- Share full design report via the device's native share sheet
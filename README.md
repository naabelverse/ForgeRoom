# ForgeRoom

Multi-Modal AI-Assisted Interior Design Mobile Application (PSM project).

A Flutter app + Node.js/Express/MongoDB backend that takes a room photo,
description, dimensions, and style preference, and returns a personalized design plan
(layout, color palette, decoration ideas, real furniture product links) and a render
of the room furnished with the suggested products. It ships as a PWA at
https://forgeroom.naabel.com (API at https://api.forgeroom.naabel.com).

## Stack

| Layer | Tech |
|---|---|
| App | Flutter (Dart), Provider state management; web (PWA) and Android API 29+ |
| Backend | Node.js + Express, MongoDB Atlas, JWT auth, Google sign-in |
| VLM | Anthropic Claude (`claude-sonnet-5-5`, vision) for room photo analysis |
| LLM | Same Claude model for the design plan (one `ANTHROPIC_API_KEY` covers both); OpenAI `gpt-image-2` is optional, for the room render only |
| Furniture | IKEA Malaysia search via RapidAPI (`ikea10.p.rapidapi.com`), cached per keyword in MongoDB for 24h; a failed search falls back to an IKEA search link |

## Modules (per Chapter 1)

1. **User Authentication** — register / login / session
2. **Multi-Modal Input** — photo + description + dimensions + style
3. **AI Design Engine** — VLM analyzes the photo, LLM generates the plan
4. **Furniture Product Recommendation** — retailer-API-driven product cards
5. **Design Output & Management** — save to history, share via native share sheet

## App features

- **Account** — email/password or Google sign-in, forgot password by emailed OTP,
  change password, delete account (password accounts re-enter the password)
- **Home & Explore** — quick-start styles, recent designs, a catalogue of 21 styles
  with search, and a "Surprise me" wheel that picks a style at random
- **Design input** — room photo (camera or gallery), room type (or a custom one),
  length / width / height (required), and style; the screen lists what is still missing
- **AI design** — Claude vision reads the photo, Claude writes the plan, and
  `gpt-image-2` renders the furnished room (optional)
- **Report** — before/after compare, layout, colour palette, decoration ideas,
  IKEA Malaysia product cards with an estimated total, and share via the native share sheet
- **History** — designs save automatically; favourite or delete them
- **Profile** — name and photo, design stats, default style, measurement unit,
  notification preferences, help & support messages, app rating (feedback),
  about, privacy policy, terms, licences
- **Plans** — Free gives 2 designs a month (Kuala Lumpur calendar month); a Pro pass
  (RM9.90) gives 25 designs for 30 days, and unused designs carry over to the next
  pass. The app shows the remaining quota, a paywall when it runs out, and the pass
  end date. Online purchase is hidden until FPX payments are switched on; until then
  an admin grants passes
- **Notifications** — in-app notifications sheet and announcements posted by admins

## Project structure

```
forgeroom/
  backend/                    Node.js + Express API
    server.js
    models/   User, Design, Image, Otp, Feedback, Announcement, IkeaCache,
              Generation, Payment, SupportMessage, ApiUsage, AuditLog
    routes/   auth, designs, images, ai, feedback, announcements, billing, support, admin
    middleware/ auth.js
    test/     api, billing, plan, admin, mailer tests (node:test)
  lib/                        Flutter app
    main.dart                 main app entry
    admin_main.dart, admin/   admin console (admin.forgeroom.naabel.com)
    models/   user, design_report, furniture_product, app_notification, billing
    services/ auth, vlm, llm, image_gen, furniture_api, storage, notification,
              announcements_api, billing
    providers/ auth_notifier, design_flow_provider, notifications_provider
    widgets/  forge_button, forge_card, product_card, ...
    screens/  splash, landing, login, register, forgot_password, home, explore,
              input, loading, report, history, profile, license
    utils/    theme, constants, prompt_builder, style_catalog, measurement_unit, ...
  test/                       Flutter tests
  web/                        PWA shell + Caddyfile for hosting build/web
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

AI and catalogue keys (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `RAPID_API_KEY`)
live in `backend/.env`; the app reaches them through the backend's `/api/ai`
proxy, so they never ship in the app bundle.

Without keys the full UI flow still works: no Anthropic key gives a demo
design plan (flagged as demo on the report), no OpenAI key skips the room
render, and no RapidAPI key turns each furniture card into an IKEA search link.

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
| GET  | `/health` | — | — |
| POST | `/api/auth/register` | `{name,email,password}` | — |
| POST | `/api/auth/login` | `{email,password}` | — |
| POST | `/api/auth/google` | Google ID token | — |
| POST | `/api/auth/forgot-password/request-otp` | `{email}` | — |
| POST | `/api/auth/forgot-password/verify-otp` | `{email,code}` | — |
| POST | `/api/auth/reset-password` | email, code, new password | — |
| GET  | `/api/auth/me` | — | Bearer |
| PATCH | `/api/auth/me` | profile fields | Bearer |
| DELETE | `/api/auth/me` | `{password}` (password accounts) | Bearer |
| POST | `/api/auth/change-password` | current + new password | Bearer |
| GET  | `/api/designs` | — | Bearer |
| GET  | `/api/designs/favourites` | — | Bearer |
| GET  | `/api/designs/:id` | — | Bearer |
| POST | `/api/designs` | DesignReport JSON | Bearer |
| DELETE | `/api/designs/:id` | — | Bearer |
| PATCH | `/api/designs/:id/favourite` | — | Bearer |
| POST | `/api/images` | image upload | Bearer |
| GET  | `/api/images/:id` | — | — |
| POST | `/api/ai/generations` | — (reserves one design from the quota; 402 when none left) | Bearer |
| POST | `/api/ai/vlm` | room photo | Bearer + `X-Generation-Id` |
| POST | `/api/ai/llm` | design prompt | Bearer + `X-Generation-Id` |
| POST | `/api/ai/image` | render prompt + reference photos | Bearer + `X-Generation-Id` |
| GET  | `/api/ai/ikea?keyword=` | — | Bearer |
| POST | `/api/feedback` | `{rating,comment}` | Bearer |
| POST | `/api/support` | `{topic,message}` (topic: design, bug, idea) | Bearer |
| GET  | `/api/billing/me` | — (plan, quota, last 5 payments) | Bearer |
| GET  | `/api/announcements` | — | — |

`/api/admin/*` serves the admin console and needs an admin account.
Exact request fields are validated in `backend/routes/`.

## Special features (per PSM Chapter 1, section 1.4.2)

- Comprehensive AI-generated design report (layout / palette / decoration)
- Real-time furniture product recommendations from IKEA Malaysia
- Multi-modal input processing (photo + text + numeric + categorical)
- Save designs to per-user history (MongoDB)
- Share full design report via the device's native share sheet
- Free and Pro plans with a per-user design quota
# Cheese — Pay-to-unblock app blocker for iOS

iOS app that blocks selected apps with a shield and lets users **pay to unblock** for a set duration (e.g. $1 for 30 minutes). Same pattern as **One Sec** and **Opal**.

## Features

- **Block apps** via Family Controls (Screen Time API) with a custom shield.
- **Pay to unblock** with Stripe; re-block automatically after a timer.
- **Dashboard**: total spent, this week, unblocks count, recent payments.
- **Savings goal**: set a weekly or monthly spending limit and track “saved” vs target.
- **Monetization**: optional platform fee (% of each payment) and/or subscription gate.

## Tech stack

| Layer | Tech |
|-------|------|
| **iOS** | Swift, SwiftUI, FamilyControls, ManagedSettings, Stripe iOS SDK |
| **Shield** | ManagedSettingsUI (Shield Configuration + Shield Action) |
| **Backend** | Node.js, Express, Stripe, Supabase |
| **Sync** | App Groups (`group.com.cheese.app`) |

---

## Backend setup

```bash
cd backend
cp .env.example .env
# Edit .env: STRIPE_*, SUPABASE_*, PLATFORM_FEE_PERCENT (e.g. 5)
npm install
npm run dev
```

### Env vars

| Variable | Description |
|----------|-------------|
| `STRIPE_SECRET_KEY` | Stripe secret key |
| `STRIPE_PUBLISHABLE_KEY` | Publishable key (returned to iOS) |
| `STRIPE_WEBHOOK_SECRET` | From Stripe Dashboard → Webhooks → `POST /webhooks/stripe` |
| `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` | For cheese_* tables |
| `PLATFORM_FEE_PERCENT` | Optional. Your cut of each payment (e.g. 5 = 5%). Recorded in `cheese_payments.platform_fee_cents`. |
| `REQUIRE_SUBSCRIPTION` | Optional. Set to `1` to require an active subscription before allowing pay-to-unblock (402 response). |

### API

- `POST /create-payment-intent` — Body: `{ amount_cents, currency?, user_id? }`. Returns `clientSecret`, `publishableKey`. Returns 402 if subscription required and user not active.
- `POST /unblock-session` — Body: `{ duration_minutes, user_id?, payment_intent_id? }`.
- `GET /stats?user_id=` — Dashboard: `totalSpentCents`, `thisWeekCents`, `thisMonthCents`, `unblocksCount`, `savingsGoal`, `savedThisPeriodCents`.
- `GET /savings-goal?user_id=` — Current savings goal or null.
- `POST /savings-goal` — Body: `{ user_id, target_cents, period?: "week"|"month" }`.
- `GET /payments?user_id=&limit=20` — Recent payments.
- `GET /subscription/status?user_id=` — `{ active, expiresAt }`.

---

## Supabase

Migrations add:

- `cheese_profiles` — id, email, stripe_customer_id, subscription_active, subscription_expires_at
- `cheese_shield_settings` — user_id, selected_app_tokens, unblock_duration_minutes, pay_amount_cents
- `cheese_unblock_sessions` — user_id, payment_id, expires_at
- `cheese_payments` — user_id, amount_cents, platform_fee_cents, status, stripe_payment_intent_id
- `cheese_savings_goals` — user_id, target_cents, period (week|month)

RLS is enabled so users only access their own rows.

---

## iOS setup (summary)

1. New **App** in Xcode; add Cheese source files. Add **Family Controls** and **App Groups** (`group.com.cheese.app`).
2. Add **Stripe** (SPM): `https://github.com/stripe/stripe-ios` → StripePaymentSheet. Set `StripeAPI.defaultPublishableKey` at launch.
3. Add **Shield Configuration** and **Shield Action** extension targets; use the provided extension code and entitlements.
4. **Info.plist**: URL scheme `cheese`; optional `CHEESE_BACKEND_URL`, `STRIPE_PUBLISHABLE_KEY`.
5. For **Dashboard/stats**: set `cheese_user_id` in UserDefaults (e.g. after Supabase anonymous sign-in). Dashboard reads `user_id` from UserDefaults and calls `/stats`, `/payments`, `/savings-goal`.

---

## Monetization

- **Platform fee**: Set `PLATFORM_FEE_PERCENT` (e.g. 5). Each payment is recorded in `cheese_payments` with `platform_fee_cents` for your revenue tracking. The full payment goes to your Stripe account; the fee is for your own accounting (or use Stripe Connect later to split).
- **Subscription**: Create a Stripe Product/Price for e.g. $4.99/mo. Store `stripe_customer_id` and subscription status on `cheese_profiles`. Set `REQUIRE_SUBSCRIPTION=1` so `/create-payment-intent` returns 402 unless the user has an active subscription; the app shows “An active subscription is required.”

---

## File layout

```
Cheese/
├── Cheese/                 # Main app
│   ├── CheeseApp.swift
│   ├── ContentView.swift
│   ├── ShieldStore.swift
│   ├── AuthorizationManager.swift
│   ├── PaymentSheetView.swift
│   ├── PaymentSheetWrapper.swift
│   ├── PaymentSheetViewModel.swift
│   ├── Config/Config.swift
│   ├── Dashboard/DashboardView.swift
│   ├── HowItWorks/HowItWorksView.swift
│   ├── Models/StatsModels.swift
│   ├── Services/StatsService.swift
│   ├── SupabaseManager.swift
│   ├── Cheese.entitlements
│   └── Info.plist
├── CheeseShieldConfiguration/
├── CheeseShieldAction/
├── backend/
│   ├── index.js
│   ├── package.json
│   └── .env.example
└── README.md
```

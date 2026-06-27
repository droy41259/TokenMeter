# TokenMeter

A native **macOS menu bar app** that tracks how many tokens you're burning across
AI providers. It lives in your menu bar, polls each provider's **usage / billing
API** on an interval, and shows your month-to-date token total at a glance — click
it for a per-provider breakdown.

Built with **Swift + SwiftUI** (`MenuBarExtra`). No Electron, no Python runtime,
no background daemon — just a single ~ lightweight `.app`.

```
 ┌─────────────────────────────┐
 │  ⏱  Tokens this month       │
 │     1,284,002          ↻    │
 │  ───────────────────────────│
 │  ● OpenAI      in 820K·out 91K   911K │
 │  ● Anthropic   in 300K·out 73K   373K │
 │  ● Hermes      in 0 · out 0        0  │
 │  ───────────────────────────│
 │  Updated 3:42 PM     ⚙  Quit │
 └─────────────────────────────┘
```

---

> **New here? Two step-by-step guides cover everything:**
> - 📦 **[INSTALL.md](INSTALL.md)** — install & run it on any Mac (beginner-friendly).
> - 🔌 **[PROVIDERS.md](PROVIDERS.md)** — map *any* AI provider into the app, with recipes.

---

## Table of contents

- [Features](#features)
- [Requirements](#requirements)
- [Install & build](#install--build)
- [First run](#first-run)
- [Provider setup](#provider-setup)
  - [OpenAI](#openai)
  - [Anthropic](#anthropic)
  - [Custom providers](#custom-providers)
- [Configuration](#configuration)
- [How it works](#how-it-works)
- [Project structure](#project-structure)
- [Security & privacy](#security--privacy)
- [Troubleshooting](#troubleshooting)
- [FAQ](#faq)
- [Limitations](#limitations)
- [Roadmap](#roadmap)
- [License](#license)

---

## Features

- **Menu bar token counter** — a compact, always-visible total (e.g. `1.3M`) that
  updates automatically.
- **Per-provider breakdown** — input vs. output tokens for each provider in a
  click-to-open popover.
- **Built-in OpenAI & Anthropic support** — talks to their official usage
  endpoints out of the box.
- **Custom providers** — point it at *any* JSON usage endpoint (local Ollama /
  LM Studio gateway, a self-hosted model server, an internal proxy, etc.).
- **Tolerant JSON parsing** — recursively sums token fields anywhere in the
  response, so paginated/bucketed payloads work without a hard-coded schema.
- **Secure key storage** — API keys are kept in the **macOS Keychain**, never in
  plaintext on disk.
- **Configurable polling** — refresh every 1–720 minutes, or hit refresh manually.
- **Menu-bar-only** — no Dock icon, no window clutter (`LSUIElement`).

---

## Requirements

- **macOS 13 (Ventura) or newer** — required for SwiftUI's `MenuBarExtra`.
- **Swift toolchain** to build — either:
  - Full **Xcode**, or
  - **Command Line Tools** (`xcode-select --install`).
- An **API key** for each provider you want to track (see
  [Provider setup](#provider-setup) — note these need *admin*-scoped keys).

No third-party dependencies. The package has zero external SPM dependencies.

---

## Install & build

> For a beginner-friendly, click-by-click walkthrough (including installing the
> Swift tools and getting past Gatekeeper), see **[INSTALL.md](INSTALL.md)**.

Clone or copy the project, then run the build script:

```bash
cd TokenMeter
./build.sh          # compiles in release mode + assembles TokenMeter.app
open TokenMeter.app # launches it into the menu bar
```

What `build.sh` does:

1. `swift build -c release` — compiles the executable.
2. Wraps the binary in a proper `TokenMeter.app` bundle with `Info.plist`.
3. **Ad-hoc code-signs** it (`codesign --sign -`) so macOS and the Keychain are
   happy running it locally.

You can also build/run directly during development:

```bash
swift build           # debug build
swift run TokenMeter  # run without bundling (menu bar item appears)
```

### Launch at login

To keep it running across reboots:
**System Settings → General → Login Items → “+” → select `TokenMeter.app`.**

---

## First run

1. Click the **gauge icon** in the menu bar — the popover opens.
2. It ships with **OpenAI** and **Anthropic** entries, both **disabled** by default.
3. Click the **gear (⚙)** to open settings.
4. Toggle a provider **on**, paste its API key, click **Save**.
5. Choose a **refresh interval** at the bottom (default: every 30 minutes).
6. Click the **↻** button any time to refresh immediately.

The menu bar number reflects the **sum of all enabled providers' month-to-date
tokens**.

---

## Provider setup

> For the full guide to mapping **any** provider (the universal method + per-provider
> recipes + local-model notes), see **[PROVIDERS.md](PROVIDERS.md)**.

> ⚠️ **These are usage/billing endpoints — they need admin-scoped keys, not your
> everyday inference key.** A normal `sk-…` key will return `401`/`403`. That error
> is surfaced inline on the provider's row so it's obvious when the key is wrong.

### OpenAI

- **Key type:** an **Admin API key** — create one under
  *OpenAI Platform → Settings → Organization → Admin keys*.
- **Endpoint used:** `GET https://api.openai.com/v1/organization/usage/completions`
- **Auth:** `Authorization: Bearer <admin-key>`
- **Tokens parsed:** sums `input_tokens` and `output_tokens` across daily buckets.

Setup: enable the OpenAI row → paste the admin key → **Save**.

### Anthropic

- **Key type:** an **Admin API key** (`sk-ant-admin…`) — from the
  *Anthropic Console → Settings → Admin keys*.
- **Endpoint used:** `GET https://api.anthropic.com/v1/organizations/usage_report/messages`
- **Auth:** `x-api-key: <admin-key>` plus `anthropic-version: 2023-06-01`
- **Tokens parsed:** sums `uncached_input_tokens`, `cache_creation_input_tokens`,
  and `cache_read_input_tokens` as input; `output_tokens` as output.

Setup: enable the Anthropic row → paste the admin key → **Save**.

### Custom providers

For anything that isn't OpenAI/Anthropic — a local Ollama or LM Studio gateway, a
self-hosted model server, an internal usage proxy, "hermes", "openclaw", etc. —
click **Add custom provider** and fill in:

| Field | Meaning | Example |
|-------|---------|---------|
| **Name** | Label shown in the popover | `Hermes (local)` |
| **Base URL** | API host | `http://localhost:11434` |
| **Usage path** | Path of the usage endpoint | `/api/usage` |
| **Auth header** | Header that carries the key | `Authorization` or `x-api-key` |
| **Value prefix** | Text placed before the key | `Bearer ` (or leave blank) |
| **Input token keys** | JSON field name(s) summed as input | `prompt_tokens, input_tokens` |
| **Output token keys** | JSON field name(s) summed as output | `completion_tokens, output_tokens` |

Token-key fields are **comma-separated** and matched **anywhere** in the JSON
response. So if your endpoint returns:

```json
{
  "data": [
    { "date": "2026-06-01", "prompt_tokens": 1200, "completion_tokens": 340 },
    { "date": "2026-06-02", "prompt_tokens":  900, "completion_tokens": 210 }
  ]
}
```

…then with input keys `prompt_tokens` and output keys `completion_tokens`, you'd
get **2,100 in / 550 out** with no extra configuration — the parser walks the
array and sums automatically.

If the endpoint needs **no auth**, leave both the auth header value and the key
blank (the key field can stay empty for unauthenticated local endpoints — though
note the app currently treats an empty key as "not configured", so for a truly
keyless endpoint, enter any placeholder string).

---

## Configuration

| Setting | Where | Default | Notes |
|---------|-------|---------|-------|
| Enabled providers | Settings (⚙) | OpenAI & Anthropic, **off** | Toggle + Save |
| API keys | Settings (⚙) | — | Stored in Keychain |
| Refresh interval | Settings (⚙) | 30 min | 1–720 min |
| Usage window | (fixed) | Month-to-date | Since the 1st of the current month |

Persistence:

- **Provider metadata** (names, URLs, enabled flags, custom keys) →
  `UserDefaults` under `providers.v1`.
- **API keys** → macOS **Keychain** (`com.tokenmeter.apikeys`), keyed by provider UUID.
- **Refresh interval** → `UserDefaults` (`refreshMinutes`).

To wipe all settings:

```bash
defaults delete com.tokenmeter.app   # if run as a bundle
# Keychain items can be removed via Keychain Access (search "tokenmeter").
```

---

## How it works

```
┌──────────────┐    timer / manual     ┌──────────────┐
│ TokenMeterApp│ ───── refresh() ─────▶ │  UsageStore  │  @MainActor
│ (MenuBarExtra)│                       │  ObservableObject
└──────┬───────┘                        └──────┬───────┘
       │ observes totalTokens / snapshots      │ fan-out (TaskGroup)
       ▼                                        ▼
┌──────────────┐                        ┌──────────────┐
│   MenuView   │                        │ UsageService │ ──HTTP──▶ provider
│ ManageProviders                       │  build req + │           usage API
└──────────────┘                        │  sum tokens  │ ◀──JSON──
                                        └──────────────┘
                        keys ▲ │ ▼ snapshots
                        ┌──────────────┐
                        │   Keychain   │
                        └──────────────┘
```

- **`UsageService`** builds the right request per provider kind and parses the
  response by **recursively summing** the configured token keys (`sumKeys`) — no
  brittle per-provider decoding.
- **`UsageStore`** (an `@MainActor ObservableObject`) holds providers + snapshots,
  runs a polling `Timer`, and fans out all provider fetches **concurrently** with a
  `withTaskGroup`. Failures become a per-provider error string instead of crashing
  the refresh.
- **`MenuView`** renders the popover; **`ManageProvidersView`** is the settings
  screen. The menu bar label and totals update reactively via the observed store.

---

## Project structure

```
TokenMeter/
├── Package.swift                 # SwiftPM manifest (executable, macOS 13+)
├── Info.plist                    # App bundle metadata (LSUIElement = menu-bar-only)
├── build.sh                      # Compile + assemble + ad-hoc sign TokenMeter.app
├── README.md
└── Sources/TokenMeter/
    ├── TokenMeterApp.swift       # @main App + MenuBarExtra scene
    ├── Models.swift              # Provider, ProviderKind, UsageSnapshot, Formatters
    ├── Keychain.swift            # Keychain read/write/delete for API keys
    ├── UsageService.swift        # Request building + tolerant JSON token summing
    ├── UsageStore.swift          # State, persistence, polling, concurrent refresh
    ├── MenuView.swift            # Popover UI + per-provider rows
    └── ManageProvidersView.swift # Settings: enable, keys, custom providers, interval
```

---

## Security & privacy

- **API keys never touch disk in plaintext.** They go straight into the macOS
  Keychain and are read back only at request time.
- **No telemetry, no analytics, no network calls** other than directly to the
  provider usage endpoints you configure.
- All traffic is **client-side**: your Mac → the provider. There is no backend.
- The app is **ad-hoc signed** (not notarized). It runs locally without issue; it
  is not prepared for distribution to other Macs as-is (see Roadmap).

---

## Troubleshooting

**A provider row shows `HTTP 401` / `403`.**
You're using a normal inference key. These usage endpoints require an **Admin**
key — see [Provider setup](#provider-setup).

**A provider row shows a total of `0`.**
Either there's genuinely no usage this month, the key lacks usage-read scope, or
(for custom providers) the **token key names don't match** the JSON. Hit the
endpoint with `curl` and check the exact field names.

**The menu bar number doesn't update.**
Open the popover (forces a refresh on appear) or click **↻**. Confirm the provider
is **enabled** (toggle on + Saved). Check the refresh interval isn't set very high.

**Nothing appears in the menu bar after `open TokenMeter.app`.**
The menu bar may be full — try widening it / quitting another menu bar app.
Confirm the process is alive: `pgrep -x TokenMeter`.

**"App can't be opened because Apple cannot check it."**
Right-click the app → **Open**, or run `xattr -dr com.apple.quarantine TokenMeter.app`.

**Custom endpoint returns wrong totals.**
The parser sums every matching key in the whole document. If your payload contains
the same key in both per-request *and* a rolled-up total, you'll double count —
choose key names that appear at only one level.

---

## FAQ

**Does this count tokens live, per request?**
No — it reads the provider's **usage/billing API**, which is account-wide and
updated periodically (often a few minutes behind). For live per-request metering
you'd run a local proxy in front of your tools (a different data source).

**Can it show cost in dollars?**
Not in this version — it tracks tokens. Cost is on the [roadmap](#roadmap).

**Can I track multiple OpenAI orgs / multiple keys?**
Yes — add additional providers (use a Custom provider, or duplicate the built-in
config) each with its own key.

**Where's the usage window — can I see today / last 7 days?**
Currently fixed to **month-to-date**. A window toggle is on the roadmap.

**Does it work offline / with local models?**
Yes, if your local runtime (Ollama, LM Studio, vLLM, etc.) exposes a JSON usage
endpoint — wire it up as a Custom provider.

---

## Limitations

- Usage window is **month-to-date** only (not configurable yet).
- Reflects provider-reported numbers, which can lag real time by minutes.
- Built-in endpoints assume the current OpenAI/Anthropic usage API shapes; if a
  provider changes its schema, update the keys in `UsageService` / `Models`.
- Single-page fetch (daily buckets for the current month fit comfortably); very
  long windows would need pagination handling.
- Ad-hoc signed, not notarized — fine locally, not ready for redistribution.

---

## Roadmap

- [ ] **Cost in $** via the providers' cost endpoints / configurable pricing.
- [ ] **Window toggle** — today / 7-day / 30-day / month-to-date.
- [ ] **Per-model breakdown** within a provider.
- [ ] **Sparkline / mini chart** of daily usage in the popover.
- [ ] **Budget alerts** — notify when crossing a token/cost threshold.
- [ ] **Notarized release** + signed DMG for easy install.

---

## License

MIT — do whatever you like; no warranty. Replace this section with your preferred
license text if you intend to distribute.

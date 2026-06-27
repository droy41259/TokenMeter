# Mapping AI providers into TokenMeter

TokenMeter reads each provider's **usage API** — an HTTP endpoint that returns,
as JSON, how many tokens an account has used. This guide explains the model
clearly so you can add **any** provider, then gives ready-made recipes.

> **The one thing to understand first:** TokenMeter does **not** sit between you
> and the model counting tokens live. It periodically **asks the provider's own
> usage endpoint** "how many tokens have I used?" and displays the answer. So a
> provider only works here if it **exposes a usage/billing API that returns token
> counts**. Most major hosted providers do (usually behind an *admin* key). Some
> smaller or local ones don't — see [What if there's no usage API](#what-if-a-provider-has-no-usage-api).

---

## The mental model

For each provider, TokenMeter needs five things:

| # | What | Example |
|---|------|---------|
| 1 | **Base URL** | `https://api.openai.com` |
| 2 | **Usage path** | `/v1/organization/usage/completions` |
| 3 | **Auth header** | `Authorization` or `x-api-key` |
| 4 | **Value prefix** | `Bearer ` (or empty) |
| 5 | **Token field name(s)** in the JSON | `input_tokens`, `output_tokens` |

You put these into the **Add custom provider** form (gear ⚙ → *Add custom
provider*). OpenAI and Anthropic come pre-wired, so for those you only paste a key.

### How TokenMeter reads the numbers

It calls the endpoint, then **recursively scans the entire JSON response and sums
every number found under your named token fields** — no matter how deeply nested.
That means responses shaped as a list of daily buckets just work:

```json
{ "data": [
    { "date": "2026-06-01", "input_tokens": 1200, "output_tokens": 340 },
    { "date": "2026-06-02", "input_tokens":  900, "output_tokens": 210 }
] }
```

→ with input field `input_tokens` and output field `output_tokens`, you get
**2,100 in / 550 out**. You don't describe the structure — only the field names.

---

## The universal 5-step method (works for any provider)

Use this whenever a provider isn't in the recipe list below.

### 1. Find the usage endpoint
In the provider's API docs, search for **"usage"**, **"billing"**, **"cost"**, or
**"reporting"**. Note the full URL and which **API key type** it needs (many
require an **admin / organization** key, not a normal inference key).

### 2. Test it with `curl`
Confirm it works and see the real JSON before touching the app. Example shape:

```bash
curl -s "https://api.example.com/v1/usage?start=2026-06-01" \
  -H "Authorization: Bearer YOUR_KEY" | python3 -m json.tool
```

### 3. Identify the token fields
In the JSON output, find the keys holding token counts. Common names:

| Concept | Common field names you'll see |
|---------|-------------------------------|
| Input / prompt | `input_tokens`, `prompt_tokens`, `n_prompt_tokens`, `prompt_eval_count` |
| Output / completion | `output_tokens`, `completion_tokens`, `n_generated_tokens`, `eval_count` |
| Cached input (Anthropic) | `cache_read_input_tokens`, `cache_creation_input_tokens` |

### 4. Note the auth style
- `Authorization: Bearer <key>` → **Auth header** = `Authorization`, **prefix** = `Bearer ` (with the trailing space).
- `x-api-key: <key>` → **Auth header** = `x-api-key`, **prefix** = *(empty)*.
- A custom header? Put its name in **Auth header** and the prefix (often empty).

### 5. Enter it in TokenMeter
Gear ⚙ → **Add custom provider** → fill in Base URL, Usage path, Auth header,
Value prefix, and the comma-separated input/output field names → paste the key →
**Save** → **Enable** → **↻**.

> **Gotcha — don't double-count.** The parser sums a field everywhere it appears.
> If the payload contains both per-request rows *and* a pre-summed `total` using
> the same field name, you'll count twice. Pick field names that occur at only one
> level, or point at a sub-path the provider gives for that purpose.

---

## Provider recipes

Legend: **✅ Built-in** = pre-configured, just add a key. **🛠 Custom** = add via
the custom-provider form. **🔎 Verify** = confirm the exact endpoint/fields in the
provider's current docs before relying on it — APIs change, and I'd rather you
check than trust a stale value.

### OpenAI — ✅ Built-in

| Field | Value |
|-------|-------|
| Key type | **Admin API key** (Settings → Organization → Admin keys) |
| Base URL | `https://api.openai.com` |
| Usage path | `/v1/organization/usage/completions` |
| Auth header / prefix | `Authorization` / `Bearer ` |
| Input / output fields | `input_tokens` / `output_tokens` |

Just enable the OpenAI row and paste an **admin** key. A normal `sk-…` key returns
`401`.

### Anthropic — ✅ Built-in

| Field | Value |
|-------|-------|
| Key type | **Admin API key** (`sk-ant-admin…`) |
| Base URL | `https://api.anthropic.com` |
| Usage path | `/v1/organizations/usage_report/messages` |
| Auth header / prefix | `x-api-key` / *(empty)* — also sends `anthropic-version: 2023-06-01` |
| Input fields | `uncached_input_tokens`, `cache_creation_input_tokens`, `cache_read_input_tokens` |
| Output fields | `output_tokens` |

Just enable the Anthropic row and paste an **admin** key.

### Azure OpenAI — 🛠 Custom · 🔎 Verify

Azure reports usage through **Azure Monitor metrics**, not a simple per-account
token endpoint, so there's no one-line recipe. Two practical options:
- If your org fronts Azure OpenAI with a **gateway/proxy** that exposes a usage
  JSON endpoint, point TokenMeter at that.
- Otherwise track it as part of an internal usage proxy (see below).

### OpenRouter — 🛠 Custom · 🔎 Verify

OpenRouter's key/credits endpoint reports **spend in dollars/credits**, and its
per-generation stats are **per request**, not a cumulative token total. There
isn't a clean "total tokens this month" field, so TokenMeter (which sums tokens)
is a poor fit unless you aggregate generations yourself. Check OpenRouter's current
API docs — if they add a token-usage summary, map it with the universal method.

### Mistral / Groq / Together / Fireworks / DeepSeek / Cohere — 🛠 Custom · 🔎 Verify

These are **OpenAI-compatible for inference**, but their **usage/billing APIs
differ and change**, so I won't hand you an endpoint I can't currently guarantee.
Use the [universal 5-step method](#the-universal-5-step-method-works-for-any-provider):
find the usage endpoint in *that provider's* dashboard/API docs, `curl` it,
read the token field names, and plug them in. The auth is almost always
`Authorization: Bearer <key>`.

### Google Gemini (AI Studio / Vertex) — 🛠 Custom · 🔎 Verify

Google surfaces usage through **Google Cloud Monitoring / billing**, not a single
token endpoint. Unless you have a gateway exposing token totals as JSON, this one
typically needs the proxy approach below.

### A self-hosted / internal usage proxy — 🛠 Custom (recommended for "everything else")

If your team runs a gateway (LiteLLM, Helicone, a homemade proxy, etc.) that logs
token usage, expose a tiny endpoint like:

```
GET /usage?since=month   →   { "input_tokens": 1234567, "output_tokens": 234567 }
```

Then map it: Base URL = your gateway, Usage path = `/usage`, fields =
`input_tokens` / `output_tokens`. This is the cleanest way to track **any** model
(including ones with no public usage API) in one place.

---

## Local models (Ollama, LM Studio, vLLM) — important note

Local runtimes return token counts **per request** (e.g. Ollama's
`prompt_eval_count` and `eval_count` in each `/api/generate` response) but they do
**not** keep a running monthly total you can poll. So there's no usage endpoint for
TokenMeter to read directly.

To track local models, run a thin logging proxy in front of them that **accumulates**
the per-request counts and exposes a `/usage` JSON endpoint — then map that proxy
as a custom provider (fields `prompt_eval_count` / `eval_count`, or whatever your
proxy emits). Polling the bare Ollama/LM Studio API won't give a meaningful total.

---

## What if a provider has no usage API?

You have three options:
1. **Use an internal proxy/gateway** that records usage and exposes a JSON total
   (best, works for any model) — see above.
2. **Aggregate yourself** — have a small script tally per-request tokens into a
   file/endpoint TokenMeter can read.
3. **Skip it** — not every provider can be tracked purely from a billing API.

TokenMeter is deliberately generic: anything that can answer *"how many tokens
have I used,"* in JSON, over HTTP, can be mapped with the universal method.

---

## Quick reference — filling in the form

```
Name:              Anything you like               (e.g. "Mistral (work)")
Base URL:          https://api.<provider>.com       (scheme + host, no trailing path)
Usage path:        /v1/usage                        (the usage endpoint path)
Auth header:       Authorization                    (or x-api-key, or custom)
Value prefix:      Bearer                            (note trailing space; or empty)
Input token keys:  prompt_tokens, input_tokens      (comma-separated, matched anywhere)
Output token keys: completion_tokens, output_tokens (comma-separated, matched anywhere)
API key:           paste your key                   (stored in macOS Keychain)
```

Then **Enable** the row, **Save**, and hit **↻**. If you see `HTTP 401/403`, the
key is wrong or lacks usage scope. If you see `0`, either there's no usage yet or
the **token field names don't match** — re-check with `curl`.

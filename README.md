# Maximus — Personalized AI Marketing Agent

An autonomous marketing agent that watches X (Twitter) for relevant conversations, generates on-brand quote-tweets using your company's voice, gets your approval over Telegram, and posts — then learns which content approach is working and self-adapts its templates over time.

Built on [OpenClaw](https://openclaw.ai) running on [Lightning AI](https://lightning.ai), with [Validia Utopia](https://github.com/vaulpann/utopia) for self-healing content generation and IFTTT webhooks for X posting.

---

## What It Does

Every heartbeat cycle, the agent:

1. **Finds tweets worth reacting to** — reads from a queue of X posts (populated via IFTTT or mock data), skips anything already processed
2. **Scores relevance** — uses Claude to rate each tweet 1–10 against your company profile; anything below 7 is skipped
3. **Selects a campaign template** — picks from a rotating set of content strategies (Problem Acknowledgment, Solution First, Social Proof)
4. **Generates a quote-tweet** — uses your locked company profile and product facts to write a reply that sounds like your brand, not an ad
5. **Sends a Telegram preview** — shows you the draft with `APPROVE / SKIP / edit instruction` options
6. **Posts to X via IFTTT** — on approval, fires a webhook that triggers the actual post
7. **Logs engagement and adapts** — after every N posts, compares template performance; if one template is significantly underperforming, it rewrites the template's angle automatically and notifies you

---

## Architecture

```
[OpenClaw Heartbeat — every 30s]
         │
         ▼
  Load brand context
  (company_profile + product_profile skills)
         │
         ▼
  Pick next unprocessed tweet
  (pending_tweets.json → mock_tweets.json)
         │
         ▼
  Score relevance via Claude (1–10)
  Skip if < 7
         │
         ▼
  Select campaign template
  (lowest post_count wins)
         │
         ▼
  Generate quote-tweet
  ┌──────────────────────────────────┐
  │  Normal path: Claude LLM call    │
  │  FORCE_UTOPIA_FAILURE path:      │
  │    utopia_generate.py (Python)   │
  │    → deliberate failure          │
  │    → Utopia self-heals & retries │
  └──────────────────────────────────┘
         │
         ▼
  Send Telegram preview for approval
         │
         ├── APPROVE → POST via IFTTT webhook → log
         ├── SKIP    → log (score = 0)
         └── [edit]  → revise + re-preview
         │
         ▼
  Log to engagement_log.json
  Update campaign_templates.json (post_count, avg_engagement)
         │
         ▼
  Adaptation check (every 3 posts per template)
  If best vs worst gap ≥ 20 engagement points:
    → Rewrite worst template's prompt_hook
    → Reset its counters
    → Notify via Telegram
```

---

## Key Components

### `openclaw_remote/workspace/`

The agent's live workspace on Lightning AI. All runtime files live here.

| File | Purpose |
|---|---|
| `HEARTBEAT.md` | The agent's operating instructions — the full cycle it runs on every heartbeat |
| `campaign_templates.json` | Three content templates with engagement tracking and auto-adaptation |
| `pending_tweets.json` | Queue of real tweets to process (populated via IFTTT) |
| `mock_tweets.json` | Fallback demo tweets (includes a `FORCE_UTOPIA_FAILURE` test case) |
| `engagement_log.json` | Per-post log with template ID, generated text, action, and engagement score |
| `processed_tweet_ids.json` | Deduplication guard — prevents re-processing the same tweet |
| `utopia_generate.py` | Python content generator wrapped with Utopia's `@utopia` self-healing decorator |
| `skills/company_profile/SKILL.md` | Locked brand identity, tone of voice, what we never say |
| `skills/product_profile/SKILL.md` | Locked product facts — shipped features, pricing, metrics, URLs |

### `openclaw_remote/openclaw.json`

OpenClaw gateway configuration: model selection (Claude via Lightning AI proxy), heartbeat schedule, Telegram channel, IFTTT credentials (via env vars).

### `initial_openclaw.json`

Template version of `openclaw.json` — use this as the base when setting up a new instance.

---

## Campaign Templates

The agent rotates through three content strategies and tracks which one drives better engagement:

| ID | Name | Angle |
|---|---|---|
| T1 | Problem Acknowledgment | Lead with the pain point from the tweet, pivot to the product |
| T2 | Solution First | Open with what the product does, tie it back to the tweet's context |
| T3 | Social Proof | Open with a credibility signal (users, ratings), connect to the tweet |

After every 3 posts per template, if the engagement gap between the best and worst template exceeds 20 points, the worst template's `prompt_hook` is automatically rewritten with a new angle and its counters reset. The agent notifies you over Telegram with a before/after summary.

---

## Self-Healing with Utopia

One tweet in the demo set contains the marker `FORCE_UTOPIA_FAILURE`. When the agent processes it, `utopia_generate.py` deliberately raises a `RuntimeError`. Validia's `@utopia` decorator intercepts the exception, sends it to an AI for a fix, and retries automatically — producing a valid tweet draft. The Telegram message marks it as `🔧 Utopia Self-Healing Triggered`.

This demonstrates Utopia's error-recovery loop as a production reliability layer around AI-generated content.

---

## Customising for Your Company

This is built as a template. To run it for a different product:

1. **Edit `skills/company_profile/SKILL.md`** — replace TravelSnap's identity with your company name, what you do, who you build for, your tone of voice, and phrases you never use
2. **Edit `skills/product_profile/SKILL.md`** — list your shipped features, pricing, key URLs, and metrics
3. **Update `openclaw.json`** — set your Telegram chat ID, heartbeat schedule, and model preference
4. **Configure IFTTT** — create a Webhooks applet that posts to X on trigger; set `IFTTT_EVENT` and `IFTTT_KEY` as environment variables on Lightning AI
5. **Set up IFTTT → `pending_tweets.json`** — create a second IFTTT applet that watches your target X keywords and appends matching tweets to `pending_tweets.json`

No code changes required for a different brand — the agent reads everything from the skill files.

---

## Environment Variables

Set these on Lightning AI before starting the studio:

| Variable | Purpose |
|---|---|
| `LIGHTNING_API_KEY` | Lightning AI API key (model access + gateway auth) |
| `TELEGRAM_BOT_TOKEN` | Telegram bot token from @BotFather |
| `IFTTT_KEY` | IFTTT Webhooks service key |
| `IFTTT_EVENT` | IFTTT event name that triggers the X post applet |

---

## Stack

| Layer | Technology |
|---|---|
| Agent runtime | [OpenClaw](https://openclaw.ai) on [Lightning AI](https://lightning.ai) |
| LLM | Claude (Anthropic) via Lightning AI proxy |
| Messaging / approval | Telegram Bot API |
| X posting | [IFTTT](https://ifttt.com) Webhooks → X applet |
| X feed input | IFTTT X monitoring → webhook → `pending_tweets.json` |
| Self-healing content | [Validia Utopia](https://validia.io) (`utopia-runtime` Python package) |
| Scheduling | OpenClaw native heartbeat |

---

## Repo Structure

```
.
├── initial_openclaw.json          # OpenClaw config template
├── openclaw_remote/
│   ├── openclaw.json              # Live gateway config (env vars, model, heartbeat)
│   ├── canvas/index.html          # OpenClaw web UI canvas
│   ├── clawdhub/config.json       # Plugin registry
│   ├── cron/jobs.json             # Cron job definitions
│   ├── on_start_additions.sh      # Lightning AI startup additions
│   └── workspace/                 # Agent's live filesystem
│       ├── HEARTBEAT.md           # Agent operating instructions
│       ├── AGENTS.md              # Agent behaviour rules
│       ├── SOUL.md                # Agent identity
│       ├── USER.md                # User context
│       ├── TOOLS.md               # Available tools reference
│       ├── campaign_templates.json
│       ├── mock_tweets.json
│       ├── utopia_generate.py
│       └── skills/
│           ├── company_profile/SKILL.md
│           └── product_profile/SKILL.md
├── docs/
│   ├── STATUS.md
│   ├── brainstorms/
│   ├── plans/
│   └── solutions/
└── product_idea.md
```

Now I have a clear picture of OpenClaw — it's a personal AI assistant with **browser control, cron/heartbeat scheduling, skills/plugins, persistent memory, and full system access**, deployed cloud-hosted on Lightning AI. This is actually a perfect fit. Here's the full refined architecture:

***

## What We're Building

A **marketing autopilot skill suite** running inside one OpenClaw instance on Lightning AI. Every 5 hours, it wakes up, scans X, filters for relevant posts, generates business-aware content using your company profile + S3 images, sends you a Telegram/Discord preview for approval, and then posts on your behalf.

***

## System Architecture

The pipeline has **5 skills** wired together in a sequential flow, triggered by OpenClaw's native heartbeat scheduler:

```
[Heartbeat: every 5h]
        │
        ▼
┌─────────────────────┐
│  SKILL 1: X Scanner │  ← Browser automation OR X API v2 Free
│  Scrapes X feed /   │    Pulls last ~50 posts from target accounts
│  keyword search     │    + trending posts in your niche
└────────┬────────────┘
         │  Raw post list (JSON)
         ▼
┌──────────────────────────┐
│  SKILL 2: Relevance Gate │  ← Claude LLM call
│  Reads company_profile   │    Scores each post 0–10 for relevance
│  .md + keyword rules     │    Filters out anything < threshold
│                          │    Deduplicates (memory check)
└────────┬─────────────────┘
         │  Filtered post list (usually 1–3 posts)
         ▼
┌──────────────────────────┐
│  SKILL 3: Image Picker   │  ← AWS S3 SDK
│  Reads S3 bucket index   │    Picks best-fit image for each post
│  Matches image tags to   │    (company maintains a metadata JSON
│  post topic              │     alongside images in bucket)
└────────┬─────────────────┘
         │  Post + selected image path
         ▼
┌──────────────────────────────┐
│  SKILL 4: Content Generator  │  ← Claude LLM call (main creative step)
│  Inputs:                     │
│    - Original tweet text     │
│    - company_profile.md      │
│    - Future roadmap section  │
│    - Selected image          │
│  Output: quote-tweet draft   │
│  (text + image attachment)   │
└────────┬─────────────────────┘
         │  Draft content package
         ▼
┌───────────────────────────────┐
│  SKILL 5: Approval + Poster   │  ← Telegram Bot (or Discord webhook)
│  Sends preview message:       │
│    "Here's your draft tweet:  │
│     [text] + [image preview]  │
│     Original: [link]          │
│     ✅ Approve  ❌ Skip"       │
│  On ✅: posts via X API       │
│  or browser automation        │
└───────────────────────────────┘
```

***

## Skill-by-Skill Breakdown

### Skill 1 — `x_feed_monitor`

Since you don't have X API keys yet, there are **two viable paths**:

| Option | How | Pros | Cons |
|---|---|---|---|
| **X API v2 Free** | `tweepy` library, search endpoint | Clean, reliable, structured JSON | $0 but needs dev account approval (~1 day wait) |
| **Browser automation** | OpenClaw's Playwright/browser control, scrapes `x.com` while logged in | No API key needed | Fragile to UI changes, rate-limited by X |

**Recommendation**: Get the X Developer Free account — it takes <24h and the free tier gives 500K tweet reads/month and 1,500 posts/month. That's more than enough for this prototype. Browser automation is the fallback.

The skill will search for **specific keywords + accounts**, not just the raw general feed. You'll define a `watch_config.json` like:
```json
{
  "keywords": ["travel market", "tourism app", "travel tech"],
  "accounts": ["@levelsio", "@naval", "@paulg"],
  "min_likes": 100,
  "min_retweets": 20
}
```

***

### Skill 2 — `relevance_gate`

This is the **most important filter**. It calls Claude with:
- The post text
- Your `company_profile.md` (Source 1)
- A scoring rubric like: *"Does this post touch a problem our app solves? Could our product be positioned as a response to this?"*

Posts scoring below **7/10** are dropped. OpenClaw's persistent memory stores post IDs of already-processed tweets so nothing gets double-triggered.

***

### Skill 3 — `s3_image_picker`

Your S3 bucket needs a **companion metadata file** (`image_index.json`) like:
```json
[
  { "file": "tourism-app-screenshot.png", "tags": ["app", "ui", "demo"] },
  { "file": "map-feature.png", "tags": ["navigation", "travel", "map"] }
]
```
The skill reads this index, runs a semantic match against the post topic, and picks the best image. The OpenClaw instance needs AWS credentials stored as environment secrets on Lightning AI.

***

### Skill 4 — `content_generator`

This is where the business value is created. The prompt structure fed to Claude will be:

> *"You are the social media voice for [Company Name]. A popular post just said: '[tweet text]'. Using the company profile below and the image provided, generate a quote-tweet that: (1) acknowledges the original point, (2) positions our product as a relevant solution, (3) sounds authentic, not salesy. Max 280 chars for the tweet, plus a 1-sentence image caption."*

The `company_profile.md` will have sections like:
- `## What We Do`
- `## Who We're Building For`
- `## What We're Shipping Next`
- `## Our Tone of Voice`

That last section is critical — it stops Claude from sounding generic.

***

### Skill 5 — `approval_and_poster`

You get a Telegram message (OpenClaw natively speaks Telegram) that looks like:

> 🦞 **Draft post ready for review**
> **Reacting to:** @travelblogger · 45K likes
> *"The travel booking market is completely broken..."*
>
> **Your draft:**
> *"Exactly why we built [App] — one tap to go from inspiration to booked. [link]"*
> 📎 *[image preview]*
>
> `✅ Post it` · `✏️ Edit` · `❌ Skip`

On `✅`, the skill posts via X API. On `✏️`, it opens an edit prompt right in Telegram. On `❌`, it marks the post as seen in memory and moves on.

***

## Data Sources & Storage

| Source | What | Where | Format |
|---|---|---|---|
| Company Profile | Business description, roadmap, tone | Lightning AI filesystem | `company_profile.md` |
| Image Library | Marketing visuals, screenshots | AWS S3 bucket | PNG/JPG + `image_index.json` |
| Memory Store | Processed post IDs, post history | OpenClaw persistent memory | Auto-managed |
| Watch Config | Keywords, accounts to monitor | Lightning AI filesystem | `watch_config.json` |

***

## What You Still Need to Set Up

Before we write a single line of skill code:

1. **X Developer Account** — apply at developer.twitter.com (Free tier is fine). You need `API Key`, `API Secret`, `Access Token`, `Access Secret`
2. **AWS credentials** — an IAM user with `s3:GetObject` + `s3:ListBucket` on your image bucket
3. **Telegram Bot token** — create a bot via @BotFather in 2 minutes, get the token + your personal chat ID
4. **Company profile doc** — the markdown file with the 4 sections above; even a rough draft is enough to start

Once you confirm which of these you have, we can start writing the actual skill files. Want to dive into any specific skill first, or should I draft the full `company_profile.md` template and the `watch_config.json` schema to get your sources structured?
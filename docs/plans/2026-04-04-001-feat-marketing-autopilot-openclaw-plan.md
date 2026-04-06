---
title: "feat: Personalized Marketing Autopilot on OpenClaw"
type: feat
status: active
date: 2026-04-04
origin: docs/brainstorms/2026-04-04-marketing-autopilot-learning-loop-requirements.md
---

# Personalized Marketing Autopilot on OpenClaw

## Overview

Configure a live OpenClaw instance on Lightning AI to act as a marketing autopilot: it fires every 5 minutes, generates a branded quote-tweet reacting to a discovered post, sends the draft to the user via Telegram for conversational editing, and on approval posts to X via an IFTTT webhook. A background learning loop tracks which of 3 template variants performs best and adapts the underperforming one. Utopia MCP is connected for self-healing on content generation errors.

## Problem Frame

Solo founders need brand-aware, self-improving social media content without manual copy work. The system is configurable for any company via `company_profile` and `product_profile` skill files. (see origin: `docs/brainstorms/2026-04-04-marketing-autopilot-learning-loop-requirements.md`)

## Requirements Trace

- R1. Heartbeat triggers pipeline every 5 min
- R2. Reads company_profile + product_profile as OpenClaw skills
- R3. Text-only quote-style post output
- R5/R6. IFTTT search trigger primary; mock JSON fallback
- R8–R11. Telegram conversational editing: draft → chat edits → approve/reject
- R12–R13. Approved posts go to X via IFTTT webhook POST
- R14–R15. Multi-tenant: any company drops in their own profile skill files
- R16–R21. Learning loop: 3 template variants, synthesized engagement, brief adaptation summary after batch
- R22–R24. Utopia MCP server connected; content generation wrapped with self-healing; forced failure demo
- R25. Runs on Lightning AI Linux (OpenClaw already live)

## Scope Boundaries

- No S3 image picking — text only
- No direct X API — IFTTT handles both directions
- No Telegram inline keyboard buttons — conversational chat only
- Utopia self-healing only — no `utopia audit`
- No multi-channel (LinkedIn, etc.)
- Locked profile files are never edited by automation

## Context & Research

### Existing Environment

- OpenClaw `2026.2.2-3` running at `ssh s_01kncm9h94hh6rv69gp0sz9ggw@ssh.lightning.ai`
- Workspace: `/teamspace/studios/this_studio/.openclaw/workspace/`
- Config: `/teamspace/studios/this_studio/.openclaw/openclaw.json`
- Model: Claude Opus 4.5 via `custom-proxy/anthropic/claude-opus-4-5-20251101`, billed via `LIGHTNING_API_KEY`
- Heartbeat is defined under `agents.defaults.heartbeat` but has no `every` or `target` set — currently inert
- `cron.enabled` is `false` — needs enabling only if using isolated cron sessions
- No Telegram channel configured yet
- No MCP servers configured yet
- Workspace has `SOUL.md`, `USER.md`, `AGENTS.md` — no skills, no HEARTBEAT.md

### OpenClaw Heartbeat Config Shape

```json
"heartbeat": {
  "every": "5m",
  "target": "last",
  "prompt": "Read HEARTBEAT.md and follow it strictly.",
  "lightContext": true,
  "isolatedSession": false
}
```

- `target: "last"` delivers heartbeat output to the most recent conversation surface (Telegram)
- `lightContext: true` loads only HEARTBEAT.md, reducing token cost
- Telegram channel is added under `channels.telegram.accounts`

### OpenClaw MCP Server Config Shape

```json
"mcp": {
  "servers": {
    "utopia": {
      "command": "node",
      "args": ["PATH_TO_UTOPIA_MCP_INDEX_JS"],
      "env": {
        "UTOPIA_ENDPOINT": "http://localhost:7890",
        "UTOPIA_PROJECT_ID": "marketing-autopilot"
      }
    }
  }
}
```

Utopia must be installed (`npm install -g @utopia-ai/cli`) and its data service started (`utopia serve -b`) on the Lightning AI instance before MCP works.

### OpenClaw Skill File Shape

```
workspace/skills/<name>/SKILL.md
```

Frontmatter: `name`, `description`. Body: plain English instructions the agent follows when the skill is active. Skill files are loaded into context — they are not code.

### IFTTT Posting Webhook

`POST https://maker.ifttt.com/trigger/{event_name}/with/key/{ifttt_key}`  
Body: `{"value1": "<tweet text>"}`  
The applet's "Post a tweet" action uses `{{Value1}}` as the tweet body.

### IFTTT Tweet Discovery

IFTTT "New tweet from search" trigger → Webhooks action → POST to OpenClaw gateway:  
`POST https://<studio-url>/api/v1/messages` with tweet data in the body.  
OpenClaw gateway receives this as an incoming message, which the agent can process.

For the demo, tweet data from IFTTT is stored to `pending_tweets.json` in the workspace by OpenClaw when received. The heartbeat drains this queue. If empty, the heartbeat falls back to `mock_tweets.json`.

## Key Technical Decisions

- **Heartbeat drives the cycle** (not cron): Simpler config, no isolated session needed for demo. `lightContext: true` keeps token cost low.
- **HEARTBEAT.md is the orchestration brain**: All autopilot logic lives here as natural language instructions. OpenClaw reads it and executes step by step.
- **Skills are read-only profile documents**: `company_profile` and `product_profile` skills provide locked facts. The mutable campaign layer lives in `campaign_templates.json`.
- **Engagement is synthesized immediately**: On each "post", OpenClaw writes a random engagement score (biased by template) to `engagement_log.json`. No real wait time.
- **Utopia MCP wraps content generation**: The HEARTBEAT.md instructs OpenClaw to use the `utopia` MCP tool when generating content. If generation throws, Utopia self-heals. A forced failure is scripted via a special keyword in one mock tweet.
- **IFTTT webhook URLs stored in `.env`**: `IFTTT_POST_KEY` and `IFTTT_EVENT_NAME` read from environment. OpenClaw can read `.env` via shellEnv.
- **Local files are the source of truth**: All edits happen locally in `openclaw_remote/`, then synced to Lightning AI via SCP or rsync.

## High-Level Technical Design

> *This illustrates the intended approach and is directional guidance for review, not implementation specification.*

```
Every 5 minutes:
  OpenClaw reads HEARTBEAT.md
    │
    ├─ 1. Check pending_tweets.json → if empty, use mock_tweets.json
    ├─ 2. Pick next unprocessed tweet
    ├─ 3. Score relevance (LLM + company_profile skill)
    │     └─ if score < 6, skip and pick next
    ├─ 4. Select template variant (round-robin or lowest-engagement)
    ├─ 5. Generate quote-tweet via Utopia MCP (self-healing on error)
    │     └─ if forced-failure keyword detected → Utopia catches → retries
    ├─ 6. Send draft to Telegram: "Draft ready: [text]\nOriginal: [link]\nReply APPROVE, SKIP, or edit."
    ├─ 7. Wait for user reply (next incoming Telegram message)
    │     ├─ "APPROVE" / "yes" → step 8
    │     ├─ "SKIP" / "no"    → mark seen, update log, done
    │     └─ anything else    → treat as edit instruction, regenerate, loop to step 6
    ├─ 8. POST to IFTTT webhook with tweet text
    ├─ 9. Write engagement entry to engagement_log.json (synthesized score)
    └─ 10. Check if batch complete → if yes, print adaptation summary
```

## Implementation Units

- [ ] **Unit 1: Install Utopia and start its data service on Lightning AI**

**Goal:** Utopia CLI installed and MCP data service running as a background process on the Lightning AI instance.

**Requirements:** R22, R23

**Dependencies:** SSH access (already working)

**Files:**
- No local files — runs on remote via SSH

**Approach:**
- SSH in and run `npm install -g @utopia-ai/cli` then `utopia init` (non-interactive) then `utopia serve -b`
- Verify with `utopia status`
- If npm not available, install Node.js first via nvm or apt
- Note the path to the Utopia MCP index.js for the config in Unit 2

**Test scenarios:**
- Happy path: `utopia status` returns running with 0 probes
- Error path: If npm fails, fall back to manual wrapper (document in HEARTBEAT.md as a note)

**Verification:** `utopia status` returns healthy from the SSH session.

---

- [ ] **Unit 2: Update openclaw.json — heartbeat, Telegram, Utopia MCP**

**Goal:** OpenClaw fires every 5 min, sends to Telegram, and has the Utopia MCP server available as a tool.

**Requirements:** R1, R22

**Dependencies:** Unit 1 (for Utopia MCP path)

**Files:**
- Modify: `openclaw_remote/openclaw.json`

**Approach:**
- Add `every: "5m"` and `target: "last"` and `lightContext: true` to `agents.defaults.heartbeat`
- Add `channels.telegram.accounts` with `{ "main-bot": { "botToken": "${TELEGRAM_BOT_TOKEN}" } }`
- Add `mcp.servers.utopia` pointing to the installed Utopia MCP index.js with `UTOPIA_ENDPOINT=http://localhost:7890`
- Telegram bot token comes from the user — stored as `TELEGRAM_BOT_TOKEN` in the remote `.env`

**Test scenarios:**
- Happy path: After sync, OpenClaw restarts and `openclaw.json` is valid JSON with no parse errors
- Edge case: If Telegram token is missing, heartbeat still fires but delivery fails gracefully (OpenClaw logs error)

**Verification:** OpenClaw gateway accepts the config on restart (check logs via SSH).

---

- [ ] **Unit 3: Company profile and product profile skills**

**Goal:** Two skill files that provide locked brand context to every generation call.

**Requirements:** R2, R14, R15

**Dependencies:** None

**Files:**
- Create: `openclaw_remote/workspace/skills/company_profile/SKILL.md`
- Create: `openclaw_remote/workspace/skills/product_profile/SKILL.md`

**Approach:**
- `company_profile` skill: sections for Company Name, What We Do, Who We Build For, Tone of Voice, What We Never Say. Pre-filled with demo company (TravelSnap — a travel inspiration app) so the demo runs without user input.
- `product_profile` skill: sections for Core Features, Current Version, What We're Shipping Next, Pricing, Key URLs. Also pre-filled for TravelSnap.
- Both files are read-only by convention — HEARTBEAT.md instructs the agent never to edit them.
- Multi-tenant: any company replaces these two files with their own content.

**Test scenarios:**
- Happy path: Agent reads skill files and quotes the correct company name in generated content
- Edge case: Missing skill file → agent falls back to generic branding (note in HEARTBEAT.md)

**Verification:** Generate a test post manually in Telegram and confirm company name/tone appears correctly.

---

- [ ] **Unit 4: Campaign templates and data files**

**Goal:** 3 template variants with IDs, a mock tweet corpus, and empty tracking files.

**Requirements:** R16, R17, R18, R19, R5, R6

**Dependencies:** None

**Files:**
- Create: `openclaw_remote/workspace/campaign_templates.json`
- Create: `openclaw_remote/workspace/mock_tweets.json`
- Create: `openclaw_remote/workspace/engagement_log.json`
- Create: `openclaw_remote/workspace/pending_tweets.json`
- Create: `openclaw_remote/workspace/processed_tweet_ids.json`

**Approach:**

`campaign_templates.json` — 3 variants:
- `T1`: Problem-acknowledgment angle ("We noticed this too…")
- `T2`: Solution-first angle ("That's exactly why we built X…")
- `T3`: Social-proof angle ("Hundreds of travelers told us the same thing…")
Each has `id`, `name`, `prompt_hook` (a short instruction injected into the generation prompt), `post_count`, `total_engagement`.

`mock_tweets.json` — 10 pre-loaded tweets from popular travel/startup accounts covering pain points the demo company solves. One tweet contains the keyword `FORCE_UTOPIA_FAILURE` to trigger the scripted Utopia demo.

`engagement_log.json` — empty array, populated by the autopilot on each post.

`pending_tweets.json` — empty array, filled by IFTTT webhook delivery.

`processed_tweet_ids.json` — empty array, deduplication list.

**Test scenarios:**
- Happy path: All JSON files parse cleanly; agent can read and write them
- Edge case: All mock tweets processed → agent logs "no unprocessed tweets" and skips

**Verification:** `cat` each file on the remote after sync; confirm valid JSON.

---

- [ ] **Unit 5: HEARTBEAT.md — marketing autopilot orchestration**

**Goal:** The single instruction file that drives the entire autopilot cycle when OpenClaw heartbeat fires.

**Requirements:** R1–R21 (primary orchestration surface)

**Dependencies:** Units 3, 4 (files must exist to be referenced)

**Files:**
- Create: `openclaw_remote/workspace/HEARTBEAT.md`

**Approach:**
Write clear, step-by-step natural language instructions covering:

1. **Load context**: Read `company_profile` and `product_profile` skills.
2. **Find a tweet**: Check `pending_tweets.json` first; fall back to `mock_tweets.json`. Skip IDs in `processed_tweet_ids.json`.
3. **Score relevance**: Rate 1–10 against company profile. Skip if < 6.
4. **Pick template**: Select the template variant with the fewest posts (for demo variety).
5. **Generate content** (Utopia-wrapped): Use the template's `prompt_hook` + company/product context. Instruct the agent to call the `utopia` MCP tool's self-healing capability. If the tweet contains `FORCE_UTOPIA_FAILURE`, deliberately attempt an invalid generation to trigger Utopia recovery.
6. **Telegram preview**: Format the preview message clearly. State the original tweet, the draft, and template used. Tell user to reply APPROVE/SKIP or provide edit instructions.
7. **Handle reply**: If APPROVE → post via IFTTT. If SKIP → discard. Otherwise → treat as edit instructions and regenerate.
8. **IFTTT posting**: Shell out: `curl -X POST "https://maker.ifttt.com/trigger/${IFTTT_EVENT}/with/key/${IFTTT_KEY}" -H "Content-Type: application/json" -d '{"value1":"TWEET_TEXT"}'`
9. **Log engagement**: Write to `engagement_log.json` with template ID, tweet ID, synthesized score (random 10–80, but T2 gets +15 bias so it "wins" visibly in the demo).
10. **Adaptation check**: After every 3 posts on any single template, compare average scores. If the lowest-scoring template is >20 points behind the leader, rewrite its `prompt_hook` in `campaign_templates.json` with a new angle. Print a brief adaptation summary to Telegram.

**Test scenarios:**
- Happy path: Full cycle runs, Telegram receives the draft message
- Edit loop: User sends an edit instruction, agent regenerates and sends updated draft
- Utopia failure demo: `FORCE_UTOPIA_FAILURE` tweet triggers error, Utopia recovers, generation succeeds
- Adaptation trigger: After 3 posts per template, summary is printed and underperformer's hook is rewritten
- Skip path: Score < 6 tweet is skipped without sending to Telegram
- Deduplication: Already-processed tweet ID is not reprocessed

**Verification:** Full cycle visible end-to-end in Telegram within one 5-min heartbeat interval.

---

- [ ] **Unit 6: Sync all files to Lightning AI and restart OpenClaw**

**Goal:** Push all local files to the live instance and verify the system starts correctly.

**Requirements:** R25

**Dependencies:** Units 1–5 complete

**Files:**
- No new files — sync operation

**Approach:**
- SCP individual files to their correct remote paths
- Restart OpenClaw process on Lightning AI (via SSH: `pkill -f openclaw && nohup openclaw start &` or similar)
- Confirm heartbeat fires within 5 min by watching Telegram
- Verify Utopia MCP shows up as an available tool in OpenClaw

**Test scenarios:**
- Happy path: First heartbeat fires and Telegram receives a draft tweet
- Error path: If OpenClaw fails to restart, check logs at `~/.openclaw/logs/`

**Verification:** Telegram message received within 5 minutes of restart.

## Open Questions

### Resolved During Planning

- **Which model for generation?** Claude Opus 4.5 via Lightning AI proxy — already configured, no separate key needed.
- **How does OpenClaw receive IFTTT webhook tweets?** IFTTT posts to the OpenClaw gateway endpoint. OpenClaw agent sees it as an incoming message and writes it to `pending_tweets.json`. The next heartbeat picks it up.
- **Utopia integration path?** MCP server (not Python decorator) — natural fit for OpenClaw's tool-use model.

### Deferred to Implementation

- **Exact Utopia MCP index.js path**: Depends on where npm installs globally on Lightning AI. Resolve in Unit 1.
- **OpenClaw gateway message format for IFTTT**: Verify the exact endpoint and payload format by testing a real POST to the gateway during Unit 6.
- **Telegram chat ID**: User needs to provide this; store as `TELEGRAM_CHAT_ID` in remote `.env`.
- **IFTTT webhook key and event name**: User provides during setup; stored as `IFTTT_KEY` and `IFTTT_EVENT` in remote `.env`.

## Risks & Dependencies

| Risk | Mitigation |
|------|------------|
| Utopia MCP not available on Linux / npm issues | Use `nvm` to ensure Node 18+; if fails, stub self-healing with a try/catch wrapper in HEARTBEAT.md instructions |
| IFTTT X integration broken/flaky | Mock fallback for tweet discovery already planned; for posting, log the tweet as "would post" and show the curl command in Telegram |
| OpenClaw heartbeat fires but no Telegram configured | User must provide bot token + chat ID before Unit 2 sync |
| HEARTBEAT.md too long for `lightContext: true` | Keep HEARTBEAT.md under ~800 words; move verbose prompts into skill files |
| Telegram bot not added to chat | User must `/start` the bot before first heartbeat |

## Sources & References

- **Origin document:** `docs/brainstorms/2026-04-04-marketing-autopilot-learning-loop-requirements.md`
- OpenClaw heartbeat docs: `https://docs.openclaw.ai/gateway/heartbeat`
- Utopia GitHub: `https://github.com/vaulpann/utopia`
- IFTTT Webhooks: `https://ifttt.com/maker_webhooks`
- Remote config: `openclaw_remote/openclaw.json`
- Remote workspace: `openclaw_remote/workspace/`

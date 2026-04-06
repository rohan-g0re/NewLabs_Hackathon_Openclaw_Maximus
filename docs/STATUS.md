# Project Status — Personalized Marketing Autopilot
**Date:** 2026-04-04  
**Hackathon:** Personalized Agents Hackathon

---

## What We're Building

An AI marketing autopilot running on OpenClaw (Lightning AI) that:
1. Fires every 5 minutes (30s for testing)
2. Picks a tweet from a mock corpus, scores relevance against company profile
3. Generates a branded quote-tweet using one of 3 campaign templates
4. Sends the draft to the founder via **Telegram** for conversational editing
5. On approval, posts to **X** via an **IFTTT webhook**
6. Tracks engagement per template and **autonomously adapts** underperforming templates
7. Demonstrates **Utopia self-healing** when content generation fails

**Demo company:** TravelSnap (travel inspiration → one-tap booking)  
**Live instance:** Lightning AI Studio, OpenClaw gateway on port 18789

---

## Accomplished ✅

### Planning & Architecture
- [x] Requirements document — `docs/brainstorms/2026-04-04-marketing-autopilot-learning-loop-requirements.md`
- [x] Implementation plan — `docs/plans/2026-04-04-001-feat-marketing-autopilot-openclaw-plan.md`
- [x] Architecture finalised: OpenClaw → Telegram → IFTTT → X (no direct X API needed)

### Files Built & Synced to Lightning AI
All files live at `/teamspace/studios/this_studio/.openclaw/workspace/`

| File | Purpose |
|---|---|
| `HEARTBEAT.md` | 10-step autopilot cycle — the orchestration brain |
| `skills/company_profile/SKILL.md` | Locked brand facts (TravelSnap) |
| `skills/product_profile/SKILL.md` | Locked product facts, features, URLs |
| `mock_tweets.json` | 10 pre-loaded tweets (incl. Utopia failure demo tweet) |
| `campaign_templates.json` | 3 variants: Problem Acknowledgment, Solution First, Social Proof |
| `engagement_log.json` | Empty — populated on each post |
| `pending_tweets.json` | Empty queue — filled by live IFTTT tweet delivery |
| `processed_tweet_ids.json` | Empty deduplication list |
| `utopia_generate.py` | **NEW** — Utopia-wrapped content generator for self-healing demo |

### Credentials & Integrations
| Item | Detail |
|---|---|
| IFTTT applet | Webhooks trigger `post_tweet` → X "Post a tweet" on `@rohan__gore` |
| IFTTT key | In remote `.env` as `IFTTT_KEY` |
| Telegram bot | Token `8726693940:AAEzBB7...` created via @BotFather |
| Telegram credentials | Bot token + chat ID `8407271214` in remote `.env` |
| Node.js 22 | Installed via nvm on Lightning AI |
| Utopia CLI v0.4.0 | Installed globally on Lightning AI |
| `openclaw.json` | Heartbeat 30s, Telegram channel wired, synced to remote |

### Utopia Integration ✅ (Fixed)
- [x] Utopia CLI installed on Lightning AI
- [x] HEARTBEAT.md updated — **removed MCP references**, now uses shell-based approach
- [x] `utopia_generate.py` created — Python script with `@utopia` decorator for self-healing demo
- [x] `on_start_additions.sh` prepared — adds `utopia serve -b` + `pip install utopia-runtime`

**How it works now:**
- **Normal tweets** → OpenClaw agent generates content itself (no external tool)
- **Utopia demo tweet** (`mock_010` / `FORCE_UTOPIA_FAILURE`) → Agent runs `utopia_generate.py` via shell → script fails → Utopia catches error, generates fix, retries → agent reports self-healing to Telegram
- **Fallback** → If `utopia_generate.py` can't run (missing dep/key), agent generates content itself and notes the fallback

---

## Remaining ❌

### 1. Sync New Files to Lightning AI
Files changed locally that need syncing to remote:

```bash
# From local machine (PowerShell)
scp openclaw_remote/workspace/HEARTBEAT.md s_01kncm9h94hh6rv69gp0sz9ggw@ssh.lightning.ai:/teamspace/studios/this_studio/.openclaw/workspace/HEARTBEAT.md
scp openclaw_remote/workspace/utopia_generate.py s_01kncm9h94hh6rv69gp0sz9ggw@ssh.lightning.ai:/teamspace/studios/this_studio/.openclaw/workspace/utopia_generate.py
```

### 2. Install Utopia Python Runtime on Lightning AI
SSH in and run:
```bash
pip install utopia-runtime
```
Also set `OPENAI_API_KEY` or `ANTHROPIC_API_KEY` in remote `.env` for Utopia self-healing to call an LLM:
```bash
echo 'OPENAI_API_KEY=your-key-here' >> /teamspace/studios/this_studio/.env
```
If no key is available, the fallback in HEARTBEAT.md handles this gracefully.

### 3. Update `on_start.sh`
Append the contents of `openclaw_remote/on_start_additions.sh` to:
`/teamspace/studios/this_studio/.lightning_studio/on_start.sh`

### 4. Confirm OpenClaw is Running
- OpenClaw gateway running on port 18789
- Config loads without validation errors
- First heartbeat fires within 30s and a message appears in Telegram

### 5. End-to-End Test Run
Once OpenClaw is running with updated files:
- [ ] Confirm Telegram receives draft tweet within 30s
- [ ] Reply `APPROVE` → verify IFTTT posts to X (`@rohan__gore`)
- [ ] Test conversational edit: send edit instruction → verify revised draft
- [ ] Run through 3+ tweets to trigger learning loop adaptation summary
- [ ] Trigger Utopia failure demo (mock tweet `mock_010` with `FORCE_UTOPIA_FAILURE`)

### 6. Demo Prep
- [ ] Change heartbeat back to `5m` before live demo (currently `30s`)
- [ ] Verify company profile files read correctly in generation output
- [ ] Confirm adaptation message appears in Telegram after batch of 3 posts per template

---

## File Locations

| What | Where |
|---|---|
| All local project files | `D:/STUFF/Projects/Personalized_Agents_Hackathon/` |
| OpenClaw config (local copy) | `openclaw_remote/openclaw.json` |
| OpenClaw workspace (local copy) | `openclaw_remote/workspace/` |
| on_start additions | `openclaw_remote/on_start_additions.sh` |
| Remote config | `/teamspace/studios/this_studio/.openclaw/openclaw.json` |
| Remote workspace | `/teamspace/studios/this_studio/.openclaw/workspace/` |
| Remote credentials | `/teamspace/studios/this_studio/.env` |
| Lightning AI on_start script | `/teamspace/studios/this_studio/.lightning_studio/on_start.sh` |
| SSH command | `ssh s_01kncm9h94hh6rv69gp0sz9ggw@ssh.lightning.ai` |

---

## Immediate Next Steps (In Order)

1. **Sync** updated `HEARTBEAT.md` + new `utopia_generate.py` to Lightning AI
2. **Install** `pip install utopia-runtime` on remote
3. **Set** `OPENAI_API_KEY` or `ANTHROPIC_API_KEY` in remote `.env` (for Utopia self-healing)
4. **Append** `on_start_additions.sh` to remote `on_start.sh`
5. **Confirm** OpenClaw is up — check port 18789 and Telegram
6. **Test** end-to-end: Telegram draft → edit → approve → X post
7. **Test** learning loop: 3+ tweets → adaptation summary
8. **Test** Utopia failure demo (mock_010)
9. **Set** heartbeat back to `5m` for demo

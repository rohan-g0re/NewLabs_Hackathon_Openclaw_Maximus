---
date: 2026-04-04
topic: marketing-autopilot-learning-loop
---

# Personalized Marketing Autopilot — Hackathon Demo

## Problem Frame

A solo founder wants to run **repeatable, brand-aware marketing experiments on X** without manually re-tuning copy. The system discovers relevant conversations, drafts **quote-style** responses using the founder's locked product profile, publishes under a configurable safety mode, measures engagement, and **adapts its campaign templates autonomously within bounds**.

**Personalization angle:** The agent is personalized to a specific company's voice, product, and audience. It then **self-improves** by learning which messaging variants perform better — a branded agent that gets smarter over time.

**Hackathon context:** This is for the **Personalized Agents Hackathon** with a tight deadline (~2 hours to working demo). The demo must show the concept working live. To achieve this:

- Real X scanning and posting are **mocked** (pre-loaded tweets, simulated posting)
- Engagement metrics are **synthesized** and applied immediately (no real wait time). The full discover→adapt loop runs in **seconds per cycle**, not minutes or hours. "5-hour heartbeat" from `product_idea.md` is production cadence only.
- The core value — **brand-personalized content generation that self-adapts** — must be real and visible

## User flow (conceptual)

```mermaid
flowchart TB
  discover["Load candidate posts (mock data for demo)"]
  score[Score relevance via LLM]
  template[Select campaign template variant]
  draft[Draft quote post tagged with template ID]
  guard["Utopia: self-healing guard on generation"]
  publish["Publish (mock for demo / real via API if available)"]
  metrics["Collect engagement (synthesized for demo)"]
  batch[Aggregate per-template metrics in batches]
  adapt[Auto-adapt campaign layer within bounds]
  discover --> score --> template --> draft --> guard --> publish --> metrics --> batch --> adapt
  adapt --> discover
```

## Requirements

**Learning and measurement**

- **R1.** Primary outcome is **learning what messaging resonates**, not volume.
- **R2.** **Post-level engagement** (likes, reposts, replies — synthesized for demo, real in production) is the primary signal.
- **R3.** Every post carries a stable **template/variant ID** so metrics aggregate per variant.
- **R4.** Campaign-layer adaptation runs on **batched evidence** (e.g. 3–5 posts per template for demo, 5–10 for production) to avoid thrashing.

**Content governance (two layers)**

- **R5.** **Locked product-facts layer** (claims, pricing, URLs, tone-of-voice rules) is **operator-maintained** and **never edited** by automation. Lives in `company_profile.md` or equivalent.
- **R6.** **Mutable campaign layer** (template hooks, prompt scaffolding, messaging angles) can be **autonomously rewritten within bounds** — rate/magnitude limits and rollback.
- **R7.** Generated content must not fabricate or alter locked product facts. It may only position around them.

**Utopia integration (sponsor requirement)**

- **R8.** Content generation and/or template evolution functions are **wrapped with Utopia's self-healing**. When a function throws (governance violation, bad LLM output, format error), Utopia catches the error, generates a fix via LLM, and retries — without crashing the pipeline.
- **R9.** Utopia probes **may** be used for observability on the pipeline (runtime behavior, error rates, function call patterns). Feasibility depends on setup time — probe-less self-healing is acceptable for demo.

**Operations and control**

- **R10.** Posting mode is **configurable** — at minimum: human-approve vs auto-post. In demo/mock mode, "posting" means logging the draft as sent (not real X publication).
- **R11.** Control surface for the demo is **flexible** (terminal, notebook, or Streamlit). If time permits, a **Vercel-hosted dashboard** for toggles and document inspection is a stretch goal.

**Channel, format, and demo scope**

- **R12.** X only (v1).
- **R13.** Default output is **quote-style** reactions to discovered posts.
- **R14.** For the hackathon demo, **tweet discovery uses pre-loaded mock data**, not live X scanning. Live scanning via X API or browser automation is a post-hackathon enhancement.
- **R15.** For the hackathon demo, **engagement metrics are synthesized** (programmatically generated to simulate real engagement patterns) to demonstrate the feedback loop in compressed time.

## Success Criteria (hackathon demo)

- Judges can see the agent **generate brand-aware quote tweets** using **2–3 template variants** against a **small mock corpus** (~5–10 pre-loaded tweets).
- The **feedback loop is visible**: after a batch of posts (3–5 per template), the system shows which templates performed better and **autonomously adjusts the campaign layer** (e.g. rewrites one prompt block in the underperforming template).
- **Utopia self-healing is demonstrated**: a content generation error (can be a **scripted/forced failure**) is caught and recovered automatically.
- The **personalization** story is clear: the agent's output is distinctly shaped by the company profile, and it gets better over time.

## Scope Boundaries

- **Cut for hackathon:** S3 image picker (Skill 3 from `product_idea.md`). Images are not needed to demonstrate the learning loop. Can be added post-hackathon.
- **Cut for hackathon:** Real X API integration (scanning + posting). Use mock data and simulated posting.
- **Cut for hackathon:** Telegram/Discord approval bot. Use a simpler control surface.
- **Cut for hackathon:** Utopia security audit (`utopia audit`). Focus on self-healing only.
- **Non-goal:** Multi-channel (LinkedIn, etc.).
- **Non-goal:** Editing the locked product-facts layer via automation.

## Key Decisions

- **North star:** Personalized branding campaign that self-adapts. Learning is the differentiator, not posting volume.
- **Sponsor integration:** Utopia for self-healing around content generation / template evolution. Wrapping key functions with `utopia()` so errors are caught and auto-fixed.
- **Hackathon realism:** Mock tweets + synthesized engagement + compressed timing (5–10 min loops). The learning loop logic is real; the data sources are synthetic.
- **Two-layer governance:** Locked facts vs mutable campaigns. The line between them is the core safety design.
- **Adaptation cadence:** Batched (3–5 posts per template for demo).
- **Runtime:** OpenClaw on Lightning AI (Linux). Optional Vercel dashboard as stretch goal.

## Dependencies / Assumptions

- **A1.** An LLM API key (Claude or OpenAI) is available for relevance scoring and content generation.
- **A2.** OpenClaw on Lightning AI is set up and can run Python skills with cron/heartbeat scheduling.
- **A3.** Utopia CLI can be installed and initialized on the Lightning AI environment (Linux). `utopia instrument` needs to run against the content generation code.
- **A4.** For real X posting (post-hackathon), X Developer API access will be needed. Not required for the demo.

## Outstanding Questions

### Resolve Before Planning

- ~~**[Affects A2][User action]** Is OpenClaw already provisioned on Lightning AI?~~ **Resolved:** Yes, already running.
- **[Affects R8, R9][Technical — verify early]** Confirm Utopia CLI installs and `utopia instrument` runs on the Lightning AI environment. If it fails, the self-healing demo must fall back to a manual wrapper that mimics the same behavior. This is sponsor-critical — verify in the first 15 minutes of build.

### Deferred to Planning

- **[Affects R4][Technical]** Exact batch thresholds and anti-thrashing rules for the demo (3 vs 5 posts per template).
- **[Affects R6][Technical]** Representation of campaign layer: separate template files, sections within a single file, or structured JSON. Affects how Utopia wraps the editing function.
- **[Affects R8][Technical]** Which functions to wrap with `utopia()` — content generator only, or also the template adaptation step?
- **[Affects R11][UX]** Demo UI: terminal output vs Streamlit vs Jupyter notebook. Pick whatever is fastest.
- **[Affects R15][Technical]** Engagement synthesis model: random within realistic ranges, or patterned to favor certain templates so the adaptation is visibly directional in the demo.

## Next Steps

→ `/ce:plan` for implementation planning, scoped to a ~2-hour build.

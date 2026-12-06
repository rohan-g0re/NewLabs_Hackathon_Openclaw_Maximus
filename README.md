# Maximus

<p align="center">
  <img src="docs/img/cover.jpg" alt="Maximus cover" width="560">
</p>

An autonomous marketing agent that watches X (Twitter) for relevant conversations, drafts on-brand quote-tweets in your company's voice, gets your approval over Telegram, and posts. It then tracks which content approach works and rewrites its weakest template.

Built on [OpenClaw](https://openclaw.ai) running on [Lightning AI](https://lightning.ai), with [Validia Utopia](https://github.com/vaulpann/utopia) for self-healing content generation and IFTTT webhooks for X posting.

## Architecture

<p align="center">
  <img src="docs/img/architecture.png" alt="Maximus architecture" width="820">
</p>

Each heartbeat (every 30 s) the agent takes the next unprocessed tweet, scores it 1-10 against the company profile, and skips anything below 7. After every 3 posts per template, if the best and worst templates differ by 20 or more engagement points, the worst template's `prompt_hook` is rewritten, its counters are reset and you are notified.

## Campaign templates

| ID | Name | Angle |
|---|---|---|
| T1 | Problem Acknowledgment | Lead with the pain point in the tweet, pivot to the product |
| T2 | Solution First | Open with what the product does, tie it to the tweet |
| T3 | Social Proof | Open with a credibility signal, connect to the tweet |

One demo tweet contains `FORCE_UTOPIA_FAILURE`: `utopia_generate.py` raises on purpose, and Utopia's `@utopia` decorator repairs the error and retries.

## Use it for your company

1. Edit `skills/company_profile/SKILL.md` and `skills/product_profile/SKILL.md` in the agent workspace (`openclaw_remote/workspace/`).
2. Set your Telegram chat ID, heartbeat schedule and model in `openclaw.json` (template: `initial_openclaw.json`).
3. Create two IFTTT applets: one posts to X, one appends matching tweets to `pending_tweets.json`.
4. Set these on Lightning AI: `LIGHTNING_API_KEY`, `TELEGRAM_BOT_TOKEN`, `IFTTT_KEY`, `IFTTT_EVENT`.

## Layout

- `openclaw_remote/`: live OpenClaw config, cron jobs and agent workspace
- `initial_openclaw.json`: config template
- `docs/`: status notes, brainstorms and plans
- `product_idea.md`: product concept

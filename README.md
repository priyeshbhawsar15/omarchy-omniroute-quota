# AI Quota Widget for Omarchy

Live AI plan limits HUD widget pinned to monitor DP-4. The numbers come from Omarchy's own agent usage collectors, the commands its built-in agents panel reads. The plugin ID and file names keep their original `omniroute-quota` spelling so existing installs, settings and state carry over; no OmniRoute server is used.

## Sources

| Card | Omarchy collector | Shows |
| --- | --- | --- |
| GitHub Copilot | `omarchy-agent-usage-copilot` | Monthly premium allowance (plans without one, such as Copilot Free, show as disabled) |
| OpenAI Codex | `omarchy-agent-usage-codex` | 5-hour and weekly windows |
| Claude Code | `omarchy-agent-usage-claude` | 5-hour session and all-models weekly windows |
| Antigravity | `omarchy-agent-usage-agy` | Gemini 5-hour and weekly windows (the tightest one is the bar) |

Each collector is run with `--limits-only`. It finds that agent's local sign-in, honours Omarchy's agent-account selection, asks the provider, caches the answer, and reports rate limits, lapsed tokens and expired sign-ins. This plugin reads no credentials and calls no provider itself; it only reshapes the records. Model-scoped windows never stand in for the account-wide ones, collector numbers kept past a failed check are marked "(last known)", and missing telemetry stays unavailable.

One fallback: Anthropic's usage endpoint readily rate-limits clients other than Claude Code, so when the Claude collector has no limits the helper asks Claude Code itself with `claude -p /usage` (through Omarchy's account dispatcher when present). That is a local command: it uses no tokens and saves no session.

## Look

A glass card titled "Agent limits" (see the Home Assistant widget's `DESIGN.md`; `Glass.qml` is shared): Aether background at 46% alpha over compositor blur. Four provider cards in two columns. Each shows the provider, its plan, a ring for what is left of the short (5-hour) window with its reset time, and a bar for what is left of the week with its reset. Rings and bars turn to the warning colour at 10% left and the urgent colour when exhausted; numbers kept from an earlier check say "last known". A provider that is not signed in is dimmed with the reason underneath.

## Behaviour

- Startup and the refresh button run every collector. 30-second background polls reuse the last reading until `refreshIntervalSeconds` (default 120, minimum 60) has passed.
- A card whose agent is not signed in (or whose collector is missing) shows as disabled and is not counted in "signed-in providers".
- Configurable via `~/.config/omarchy/omniroute-quota.json` (`refreshIntervalSeconds`, position and size). Legacy `endpoint`/`token` keys are ignored.
- CLI helper: `omniroute-quota {refresh|fetch|status|config}`.

## Tests

`python3 -m unittest discover -s tests`

## License

MIT

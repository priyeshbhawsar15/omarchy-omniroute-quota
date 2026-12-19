# AI Quota Widget for Omarchy

Live AI plan quota HUD widget pinned to monitor DP-4, read directly with the accounts already signed in on this machine. The plugin ID and file names keep their original `omniroute-quota` spelling so existing installs, settings and state carry over; no OmniRoute server is used.

## Sources

| Card | Read from | Credentials |
| --- | --- | --- |
| GitHub Copilot | `api.github.com/copilot_internal/user` | Copilot's editor sign-in (`~/.config/github-copilot/apps.json`), else `gh auth token` |
| OpenAI Codex | `chatgpt.com/backend-api/wham/usage` | Codex CLI ChatGPT sign-in (`$CODEX_HOME` or `~/.codex/auth.json`) |
| Claude Code | `claude -p /usage` (a local command: no tokens, no session saved) | Claude Code's own sign-in |
| Antigravity | `agy usage --json` | Antigravity CLI's own sign-in |

The Omarchy agent-account selection is honoured: Claude runs through Omarchy's account dispatcher, and Codex/Claude homes resolve with `omarchy-agent-account-home` unless `CODEX_HOME`/`CLAUDE_CONFIG_DIR` is set.

## Behaviour

- Credentials are only read, never refreshed or rewritten. The Claude and Antigravity CLIs renew their own sign-ins; an expired Codex sign-in is reported until `codex` is run again.
- A provider with no local sign-in shows as disabled; missing telemetry is shown as unavailable rather than assumed to be 100%.
- Startup and the refresh button read every provider live. 30-second background polls reuse the last reading until `refreshIntervalSeconds` (default 120, minimum 60) has passed.
- A rate-limited or unreachable provider keeps its last real reading for up to an hour, marked `stale` in the state file; HTTP `429` backs that provider off for at least five minutes.
- Copilot plans without a premium-request allowance (Copilot Free) show the chat allowance instead.
- Configurable via `~/.config/omarchy/omniroute-quota.json` (`refreshIntervalSeconds`, position and size). Legacy `endpoint`/`token` keys are ignored.
- CLI helper: `omniroute-quota {refresh|fetch|status|config}`.

## Tests

`python3 -m unittest discover -s tests`

## License

MIT

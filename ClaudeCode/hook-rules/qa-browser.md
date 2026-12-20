# Browser QA — xxxxx

Environment guidance injected before browser-driving tool calls (chrome-devtools MCP **and** `playwright-cli` Bash commands).

## Headed only

Always launch the browser **headed** (`open --headed …`) for QA — never headless. Headless is
bot-blocked by Google SSO (and prod's CloudFront edge); a headed real-Chrome profile passes. Headed
needs a display — WSLg provides `DISPLAY=:0` in this WSL setup.

## Turnstile

On xxxxx.dev, xxxxx.app, creators.xxxxx.dev, and creators.xxxxx.app, ignore Cloudflare Turnstile. It is
non-blocking in these environments — do not wait on it, retry it, or treat
its presence as a failure. Continue the flow as if it weren't there.

## Account creation

Only if account creation is explicitly authorized, use the approved test email or an approved throwaway address on a real domain. If missing or unauthorized, return the blocker; non-interactive execution is not permission.

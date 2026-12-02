# Mode: Live (browser tools such as chrome-devtools or Playwright MCP)

- Start at the primary viewport — phone-first (e.g. 390×844) when mobile is the main context.
- Perform each job for real, screenshot each step as evidence, and note how long each wait takes and feels.
- Re-run the critical path with a slow mobile network preset and 4× CPU slowdown; record a performance trace around the key interaction for INP, LCP, and CLS.
- Tab through the core path and read the accessibility snapshot for names, roles, and states. Automated audits (axe, Lighthouse) are a floor, not a verdict.
- Check console errors and failed requests seen during the flow; they often explain why something feels broken.

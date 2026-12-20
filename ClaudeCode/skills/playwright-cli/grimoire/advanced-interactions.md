# Advanced browser interactions

Read only when needed. Use the assigned named session in every browser command; examples below retain familiar command names but replace any default/example session with your owned one. QA is headed, sequential and limited to approved actions. Check installed CLI support first. Never install, attach to a personal profile, persist credentials, dump secret storage, use broad cleanup or run arbitrary code during QA. Explicit authorization and tool permissions still apply.

### Core

```bash
playwright-cli -s=task-01 open --headed              # open the browser
playwright-cli -s=task-01 open --headed https://example.com/  # open and navigate
playwright-cli -s=task-01 goto https://playwright.dev
playwright-cli -s=task-01 type "search query"
playwright-cli -s=task-01 click e3
playwright-cli -s=task-01 dblclick e7
playwright-cli -s=task-01 fill e5 "user@example.com" --submit   # --submit presses Enter after filling
playwright-cli -s=task-01 drag e2 e8
playwright-cli -s=task-01 drop e4 --path=./image.png            # or --data="text/plain=hello world"
playwright-cli -s=task-01 hover e4
playwright-cli -s=task-01 select e9 "option-value"
playwright-cli -s=task-01 upload ./document.pdf
playwright-cli -s=task-01 check e12
playwright-cli -s=task-01 uncheck e12
playwright-cli -s=task-01 snapshot
playwright-cli -s=task-01 eval "document.title"
playwright-cli -s=task-01 eval "el => el.getAttribute('data-testid')" e5   # read attrs not in the snapshot
playwright-cli -s=task-01 dialog-accept                         # or dialog-accept "text" / dialog-dismiss
playwright-cli -s=task-01 resize 1920 1080
playwright-cli -s=task-01 close
```

### Navigation / Keyboard / Mouse

```bash
playwright-cli -s=task-01 go-back        # go-forward, reload
playwright-cli -s=task-01 press Enter    # ArrowDown, etc.
playwright-cli -s=task-01 keydown Shift  # keyup Shift
playwright-cli -s=task-01 mousemove 150 300
playwright-cli -s=task-01 mousedown      # mousedown right / mouseup / mouseup right
playwright-cli -s=task-01 mousewheel 0 100
```

### Save as

```bash
playwright-cli -s=task-01 screenshot --filename=page.png  # screenshot e5 --filename=element.png
playwright-cli -s=task-01 pdf --filename=page.pdf
```

### Tabs

```bash
playwright-cli -s=task-01 tab-list
playwright-cli -s=task-01 tab-new https://example.com/page
playwright-cli -s=task-01 tab-close 2
playwright-cli -s=task-01 tab-select 0
```

### Storage

```bash
playwright-cli -s=task-01 state-save auth.json       # save cookies + storage (omit name -> timestamped)
playwright-cli -s=task-01 state-load auth.json       # restore, to skip login

playwright-cli -s=task-01 cookie-list                # --domain=example.com
playwright-cli -s=task-01 cookie-get session_id      # cookie-set <name> <value> [--domain= --httpOnly --secure] / cookie-delete / cookie-clear
playwright-cli -s=task-01 localstorage-list          # localstorage-get/set/delete/clear <key> [value]
playwright-cli -s=task-01 sessionstorage-list        # sessionstorage-get/set/delete/clear <key> [value]
```

### Network control (only explicitly authorized isolated scenarios)

```bash
# Mock / control
playwright-cli -s=task-01 route "**/*.jpg" --status=404
playwright-cli -s=task-01 route "https://api.example.com/**" --body='{"mock": true}'
playwright-cli -s=task-01 route-list
playwright-cli -s=task-01 unroute "**/*.jpg"    # unroute (no arg) removes all routes
playwright-cli -s=task-01 network-state-set offline   # or: online
```

### Advanced devtools

```bash
playwright-cli -s=task-01 run-code "async page => await page.locator('.loading').waitFor({state:'hidden',timeout:10000})"
playwright-cli -s=task-01 run-code --filename=script.js
playwright-cli -s=task-01 generate-locator e5 --raw
playwright-cli -s=task-01 highlight e5 --style="outline: 3px dashed red"
playwright-cli -s=task-01 show --annotate
playwright-cli -s=task-01 pause-at <location>
playwright-cli -s=task-01 video-start video.webm
playwright-cli -s=task-01 video-chapter "Chapter Title" --description="Details" --duration=2000
playwright-cli -s=task-01 video-show-actions --duration=600 --position=top-right
playwright-cli -s=task-01 video-hide-actions
playwright-cli -s=task-01 video-stop
```

Use custom browser code only when simpler actions are insufficient and supported. Combine predictable actions if they preserve meaningful checkpoints/assertions; no bypass of normal UI, false state, external shell/filesystem or unapproved direct network writes. Do not read/run untrusted script files. Use condition-based waits, not repeated blind retries. Do not repeat a mutating action when the result is uncertain. Do not use mocks to claim actual integration QA passed. Restore authorized mocks/network state before unrelated scenarios.

Storage commands are sensitive; use only for specifically authorized isolated tasks, not regular browser QA. Do not expose auth state or reuse another person's profile. For broader session/profile/debugging/test scenarios, use the applicable supporting reference linked directly from SKILL.md.

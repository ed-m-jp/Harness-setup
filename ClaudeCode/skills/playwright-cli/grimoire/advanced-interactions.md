# Advanced browser interactions

Read only when needed. Use the assigned session prefix for all commands. Optional features require installed-version support. Follow SKILL.md and the applicable QA agent permissions; examples are not authorization.

### Additional interactions

With the assigned session prefix: `type`, `dblclick`, `drag`, `drop` (path/data), `hover`, `upload`, `dialog-accept` / `dialog-dismiss`, `resize`. Consult installed command help for arguments; basic actions are in `SKILL.md`.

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
playwright-cli -s=task-01 cookie-get <non-sensitive-name>  # cookie-set/delete/clear only if explicitly authorized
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

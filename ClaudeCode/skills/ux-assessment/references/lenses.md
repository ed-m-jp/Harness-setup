# Lenses

Seven scorecard dimensions plus a state-coverage sweep. Thresholds guide judgment, not pass/fail gates — the user's experience is the final test.

## Clarity

**Ask:** Does the user always know where they are, what this is, and what to do next?

- Purpose and primary action obvious within seconds; one primary action per screen, and it dominates visually.
- The user's words, not internal terms (SKU, entitlement, slot, status codes). Buttons name the outcome ("Pay ¥5,000", "Get tickets"), not the mechanism ("Submit", "OK"). Every field has a visible label — placeholders vanish on typing.
- Icon-only controls only for universal icons (close, search, play, share); everything else has a text label.
- Hierarchy follows importance and task order; key information above the fold on mobile.
- Interactive things look interactive, static things don't. Disabled controls say why and how to enable them.
- Location always clear (title, active nav, progress); back goes where expected.
- Recognition over recall: never make the user remember a choice, price, or code from a previous screen.
- Rare or advanced options disclosed progressively, not competing with the main path.

## Effort

**Ask:** Is this the least work the user could do to finish the job?

- Count per job — screens, taps, typed fields, decisions, seconds waiting — against the minimum possible. Every step earns its place.
- Defaults and memory: sensible preselection, remembered choices, prefilled known data, autofill wired (`autocomplete`, correct `type` and `inputmode`), wallets and passkeys where they apply.
- Small choice points with the recommended option marked; long lists searchable or grouped; 2–3 options shown directly, not in a dropdown.
- Minimal typing on mobile; natural formats accepted (spaces in card or phone numbers, full-width digits from Japanese IMEs); controls fit the data (typed fields, not a date picker, for a birthday).
- No forced detours: sign-up before value (login wall before browsing), data the job doesn't need, confirmations for reversible actions, re-entering given information.
- Primary actions reachable one-handed on phones (lower screen) and large enough to hit.
- The one thing needed to decide is up front; details available, not mandatory.

## Feedback & feel

**Ask:** Does every action get an immediate response, every wait an explanation, every outcome a clear confirmation?

| What | Guide |
|---|---|
| Direct feedback (press state, toggle, typing echo) | ≤ 100 ms feels instant |
| Action finishing with no indicator | ≤ ~1 s keeps the user's flow |
| Longer waits | show progress; past ~10 s use determinate progress, set expectations, let the user do something else |
| Core Web Vitals "good" (75th percentile) | LCP ≤ 2.5 s · INP ≤ 200 ms · CLS ≤ 0.1 |
| UI transitions | typically ~150–300 ms; never blocks input |

- Every tap acknowledges itself immediately (pressed state, inline spinner on the button); repeated taps can't double-submit.
- Waits match their shape: skeletons for content, progress for known-length work, inline indicators for actions. No frozen screens; no full-page spinner for a partial update.
- Optimistic updates only where the outcome is near-certain and reversible (likes, toggles, reordering) — never for payments or anything the user must trust.
- Success is explicit and says what's next ("Tickets sent to you@… — also in My Tickets").
- Nothing moves under the finger: images, banners, and fonts reserve space.
- Back, refresh, rotation, and app switching preserve scroll, inputs, and playback.
- Motion explains change, honors `prefers-reduced-motion`, never hijacks scroll.
- Messages that matter stay until read; transient toasts only for low-stakes confirmations.
- Judge on a mid-range phone on a slow network — fine on office Wi-Fi can be broken on a train.

## Error tolerance

**Ask:** Is it hard to make a mistake, and cheap to recover from one?

- Prevent before validating: constrain choices (unavailable options disabled, availability shown before selection); state formats and requirements before typing.
- Undo beats confirmation for reversible actions. Confirm only destructive or irreversible ones, naming the consequence on the button ("Cancel 2 tickets", not "OK"). Destructive actions never look like, or sit beside, the primary one.
- Validate on blur or submit, not per keystroke. Never clear what the user typed. Error next to the field, focus moved to the first error, summary atop long forms.
- Error messages say what happened and how to fix it, plainly, without blame; codes only as secondary detail for support.
- System failures have a path forward — offline, timeout, server error, payment declined, sold out mid-flow, session expired (never silently) — each preserving progress and offering a next step.
- Uncertain outcomes handled honestly ("We're confirming your payment — don't pay again"); retries can't double-charge.
- Every flow has an exit, every modal closes, no dead ends.

## Trust

**Ask:** Does the user feel safe committing money, data, or time — and never surprised afterward?

- Full price with fees and taxes visible as early as possible, always before commitment. Last-step fees erode trust and are regulated in some markets.
- Before committing, the user sees exactly what they get: item, date and time with time zone, quantity, seat or tier, total. Afterward: durable proof (confirmation screen plus email or receipt), findable again without remembering how.
- Controls do what their labels say; no unexpected navigation, autoplay, or moving targets.
- Data and permission requests minimal, explained when asked, after the value is clear.
- No dark patterns: preselected add-ons, fake urgency or scarcity, confirmshaming, hidden cancel or unsubscribe, disguised ads, trick wording.
- Care shows at commitment: broken images, typos, or inconsistent styling near payment make users doubt the whole product.

## Accessibility

**Ask:** Can people use it whatever their abilities, device, and situation?

WCAG 2.2 AA is the floor:
- Contrast: text ≥ 4.5:1; large text (≥ 24 px, or ≥ 18.66 px bold) ≥ 3:1; component boundaries, focus indicators, meaningful graphics ≥ 3:1.
- Color never the only signal (errors, status, selection, required fields).
- Targets ≥ 24×24 CSS px; aim for 44×44 pt (Apple) or 48×48 dp (Material) on primary touch actions.
- Keyboard: everything operable, logical order, visible focus (no outline removed without a replacement), focus never hidden under sticky headers or banners; modals trap, then restore focus.
- Screen readers: real buttons and links (not a `div` with a click handler); correct names, roles, and states, icon buttons included; headings outline the page; async results and errors announced via live regions; images have alt text or are marked decorative.
- Zoom and reflow: usable at 200% text and 320 CSS px width without horizontal scrolling.
- Motion and media: reduced motion honored, nothing flashes more than 3 times per second, video captioned, no audio-only cues.
- Dragging has a single-pointer alternative. Sign-in needs no memorizing or puzzles; paste and password managers work.
- Situational: one hand, outdoor glare (light-grey text fails first), noisy or silent places, low battery or data.
- Language: plain wording, correct `lang`, layouts that survive text expansion and CJK line breaking; dates, names, and currency in the user's locale.

## Craft

**Ask:** Does it feel like one coherent, considered product that respects the platform — and is it pleasant to use?

- Consistency: the same thing looks, behaves, and is named the same everywhere; components and tokens from the design system.
- Platform conventions: back gestures, native share and pickers where they beat custom ones, standard icons in standard places.
- Visual rhythm: consistent spacing and type scale, clean alignment, sparing emphasis, density suited to the task (scannable for browsing, focused for committing).
- Microcopy: one voice, concise and human, same terms throughout.
- Delight serves the job: personality at completion, in empty states, during waits — never at the cost of speed or clarity.
- Works at every breakpoint and in dark mode if supported; no awkward truncation or orphans.

## State coverage

Sweep each key screen and component. A missing, undesigned, or unhelpful state is a finding, usually under Clarity, Feedback & feel, or Error tolerance.

- **Empty / first use:** explains what goes here, offers the next action.
- **Loading:** initial, refresh, pagination, slow.
- **Partial:** some data failed or is stale.
- **Error:** validation, network, server, permission.
- **Offline / reconnecting.**
- **Success / done.**
- **Content extremes:** very long names and translations; 0, 1, many items; large numbers; missing images.
- **Access:** logged out, no permission, expired session, different roles.
- **Lifecycle of the core object:** every state and what each lets the user do — for an event: announced, on sale, sold out, live, ended, cancelled, postponed.

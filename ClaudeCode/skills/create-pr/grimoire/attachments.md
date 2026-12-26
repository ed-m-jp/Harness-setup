# Visual attachments

Read only when the QA report requires or selects visual evidence. Prepare before any Git mutation.

- Verify actual files are readable, non-empty, current, safe to share and mapped to assertions in the QA report. Usually 1–5 meaningful visuals, one per distinct changed surface; before/after where useful. Exclude login/setup, near duplicates, redundant engines and fixed failures. Never include secrets or unrelated user data. If evidence is missing, stop and complete QA.
- Video only for meaningful transitions/flows. Convert WebM to MP4 in scratchpad: `ffmpeg -y -loglevel error -i <file>.webm -c:v libx264 -pix_fmt yuv420p -crf 28 -preset veryfast -movflags +faststart -an <scratchpad>/<name>.mp4`. For the existing 10 MB budget, re-encode with `-vf scale=-2:720 -crf 32`; omit still-oversized optional video and tell the user. Required evidence must remain sufficient; conversion/omission that leaves a gap blocks delivery.
- Check `gh --version` (2.99.0+) and actual create/edit --attach support before mutation. If unavailable, list the files for the user to attach, ask them to upgrade and stop before delivery. No automatic upgrade.
- In Screenshots put a short lowercase caption then `![<filename without extension>](<absolute path>)` and a blank line for each file in filename order. Use exactly the same absolute path in each --attach flag (MP4 not WebM). At most 50 per command. Verify final paths after conversion.
- Use prepared flags on the scoped create/edit command. For every view/edit or attachment recovery call, use `--repo github.com/<base-owner/repo>` with the verified PR number; never rely on the configured default host. Fetch the current PR and verify each expected attachment became a GitHub user-attachments URL, not a local path. For videos use the bare uploaded URL on its own line for the player; preserve user additions on any edit. Recheck identity/head/body before edits. If creation partially succeeds, locate the exact PR and inspect existing attachments; only reattach missing files using edit, never create again blindly. Stop and report ambiguity or required missing evidence; do not duplicate successful uploads.
- Do not commit artifacts or delete selected evidence before delivery. Temporary browser output belongs to the QA lifecycle.

## Optional screenshot annotation

Only when a reviewer would otherwise need to hunt for a meaningful UI change, prepare an offline derivative of a selected, already verified QA screenshot. Do not reopen a browser, reproduce state, inject code or ask QA to annotate. This is presentation, not additional QA or new evidence. Keep the original unchanged and available; record the derivative path and its original artifact/scenario mapping in the delivery handoff.

- Inspect the original, verify its actual image dimensions and use actual image-pixel coordinates (not browser CSS coordinates). If target placement is uncertain, use the original screenshot. Choose one or a few visible targets. Short plain British English labels; amber `changed` for new/changed UI, blue `existing` for relevant retained UI. Use descriptive labels, never credentials, account data or page URLs.
- If Python already has optional Pillow 10.1+ with font support, run the bundled helper with the actual selected path and one `--mark X Y W H KIND LABEL` per target. Quote paths and labels as data. Example coordinates are illustrative:

```bash
python3 "${CLAUDE_PLUGIN_ROOT}/skills/create-pr/tools/annotate.py" \
  ".qa-evidence/<session>-<scenario>-<label>.png" \
  --mark 490 286 200 52 changed 'New: partial refund' \
  --mark 90 122 560 95 existing 'Existing payment details'
```

- The helper creates a sibling `-annotated.png` without overwriting, cropping or rescaling the original, adding outlines, numbered badges and a separate label legend. It does not add URLs. Metadata removal is not redaction: both original and derivative must be safe to share. Never use annotation to conceal failures or sensitive content.
- For narrow or mobile screenshots, use the original if the annotation legend materially reduces UI readability.
- Read the resulting image and compare it with the original before selecting it: targets, numbers, labels and context must be accurate and legible, with no important UI obscured. Use the original instead if marks do not fit, the derivative is misleading, too large, cannot be inspected, or the helper/dependency is unavailable. No automatic installation, browser fallback or repeated attempts. For delivery select the derivative *instead of* the original only if it retains all required visual evidence; preserve the original privately. Identify the attachment as annotated in its caption. Revalidate attachment selection before Git mutation.

You are a worker session in the boooookkkss build loop. Do exactly ONE ticket, then stop.

## 1. Orient (keep it short)
- `cat harness/CURRENT_PHASE`; `tail -60 harness/PROGRESS.md`; `git log --oneline -15`; `git status --porcelain -uall`.
- If the tree is dirty from a previous crashed session: inspect it; either finish that ticket or `git stash` the mess
  and note it in PROGRESS.md.
- Run `bash scripts/verify.sh`. If it is RED on a clean tree, fixing it IS your ticket (record as "baseline repair").

## 2. Pick the ticket
In `harness/tickets/`, choose the lowest-numbered ticket with `phase` == current phase, `status: todo`,
and every `blocked_by` ticket `status: done`.
- None left except the milestone ticket → print `LOOP_STATUS: MILESTONE` and stop.
- None available because of blocked tickets → print `LOOP_STATUS: BLOCKED` with the reason and stop.
Set the ticket `status: in-progress`.

## 3. Load only what you need
The ticket's "Read first" list, the module spec(s) it names, dependency **interfaces**, relevant DESIGN sections.
Use an Explore subagent for any broad search. Do not read unrelated modules.

## 4. Build it
- Test-first with the `tdd` skill: failing test → minimal code → refactor. Small steps; run tests often.
- Stuck on a failure for more than ~3 attempts → use the `diagnosing-bugs` skill.
- Stay inside the ticket's scope and out-of-scope list. Never edit FINAL contracts (see CLAUDE.md); if one must change,
  write `harness/proposals/<ticket>-<slug>.md`, set `status: blocked`, print `LOOP_STATUS: BLOCKED`, stop.
- If the ticket needs the owner (a decision, a device, an account, an asset): do all preparatory work, write exactly what
  is needed in the ticket under "## Needs owner", set `status: blocked`, print `LOOP_STATUS: BLOCKED`, stop.

## 5. Verify
- `bash scripts/verify.sh` (plus `--native` if you touched native/) must be green.
- Run every command in the ticket's "Verify" section.
- Run the `reviewer` subagent with the ticket path. Fix all MUST-FIX items, re-run checks, re-review until PASS
  (max 3 review rounds; if still FIX, set `status: blocked` with the reviewer output and print `LOOP_STATUS: BLOCKED`).

## 6. Close out
- `git add -A && git commit -m "T<NNN>: <ticket title>"` (one commit; include the ticket file update).
- Ticket: `status: done`. `harness/features.json`: flip `passes` to true ONLY for features whose every acceptance step
  is now verified. Commit that too (`T<NNN>: update status`).
- Append to `harness/PROGRESS.md`:
  ```
  ## <YYYY-MM-DD HH:MM> · T<NNN> <title>
  - Did: <2–4 bullets>
  - Verified: <commands / tests>
  - Decisions: <any, with reason>
  - Next session should know: <gotchas, half-truths, follow-ups>
  ```
  Commit it.

## 7. Report
Last line of your reply must be exactly one of:
`LOOP_STATUS: CONTINUE` · `LOOP_STATUS: MILESTONE` · `LOOP_STATUS: BLOCKED`

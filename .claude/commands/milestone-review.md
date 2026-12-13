---
description: Run the evaluator for the current phase and prepare the owner's review
---
1. Confirm every non-milestone ticket in the current phase (`harness/CURRENT_PHASE`) is `done` (list any that aren't and stop).
2. Run the `evaluator` subagent. Wait for `harness/reviews/M<phase>.md`.
3. Show me: the verdict, the scores, and the **Owner checklist** verbatim. Keep everything else in the file.
4. If NOT READY: create fix tickets from the evaluator's defects (same frontmatter format, phase = current, numbered after the last ticket, the milestone ticket `blocked_by` them), commit `M<phase>: evaluator findings`, and tell me they are ready (continue with prompt B in `prompts.md`).
5. If READY: tell me to do the owner checklist, then run `/feedback` (if I found problems) or `/new-phase` (if I accept).

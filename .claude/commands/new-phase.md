---
description: Accept the current milestone and prepare the next phase (specs → tickets)
---
The owner accepted milestone M<current phase>.

1. Mark the milestone ticket `status: done`; append an "M<n> accepted" entry to `harness/PROGRESS.md`; increment `harness/CURRENT_PHASE`.
2. For the new phase, read DESIGN §14 and the DRAFT module specs it covers. Finalise them: tighten the interfaces,
   write the abstract classes / headers in code as stubs, set status FINAL. Ask the owner only about genuine product
   decisions not already settled in DESIGN.md (use the grilling skill sparingly — most decisions are made).
3. Use the `to-tickets` skill to break the phase into tracer-bullet tickets in `harness/tickets/`, in the existing
   frontmatter format, numbered from the phase's block (phase N → tickets N00–N99), each ≤ one session of work,
   each naming its module spec(s) and the feature ids it advances. The last ticket is the milestone ticket
   (`type: milestone`, `blocked_by` all others).
4. Check every feature of this phase in `features.json` is covered by at least one ticket.
5. Commit `Phase <n>: specs finalised + tickets`. Then continue with the first ticket (per-ticket routine in `prompts.md`).

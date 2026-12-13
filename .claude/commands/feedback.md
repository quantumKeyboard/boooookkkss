---
description: Turn the owner's milestone feedback into tickets
argument-hint: "<what you found while testing>"
---
The owner tested milestone M<phase> and reports: $ARGUMENTS

1. Ask at most 3 short clarifying questions if something is ambiguous (repro steps, device, expected behaviour).
2. Write one ticket per problem in `harness/tickets/` (frontmatter format of existing tickets; phase = current;
   labels include `feedback`; acceptance criteria that a test can verify). Make the milestone ticket `blocked_by` them.
3. Commit `M<phase>: owner feedback tickets`. Tell the owner the tickets are ready (continue with prompt B in `prompts.md`).

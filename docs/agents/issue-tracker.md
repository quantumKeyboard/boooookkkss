# Issue tracker: Local Markdown (`harness/tickets/`)

Issues ("tickets") for this repo live as markdown files in `harness/tickets/`. See ADR 0007 and `harness/README.md`.
User-visible features and their acceptance steps live in `harness/features.json` (agents may change only `passes`).

## Conventions

- One file per ticket: `harness/tickets/NNN-<slug>.md`. Never a single combined tickets file.
- Numbering is by phase: phase *P* uses `P01`–`P98` (phase 0 uses `001`–`008`); `P99` (or `009` for phase 0) is the milestone ticket.
- Each file starts with GitHub-Issue-shaped YAML frontmatter:

  ```yaml
  ---
  id: 106
  title: Tracer bullet — show page 1 of an EPUB and a PDF on Windows
  phase: 1
  type: feature            # feature | spike | chore | milestone | feedback
  status: todo             # todo | in-progress | blocked | done
  labels: [engine, windows]
  milestone: M1
  blocked_by: [105]
  features: [F-ENG-04]
  modules: [reader_ffi, libreader]
  ---
  ```

- Body sections: **Goal**, **Read first**, **Tasks**, **Acceptance**, **Verify**, **Out of scope**, optionally **Needs owner**.
- **Triage labels** (from `triage-labels.md`) go in the `labels:` list next to the area labels (`engine`, `windows`, …).
  Category is `bug` or `enhancement`; at most one state role at a time.
- **Workflow state** is the `status:` field, not a label: `todo` → `in-progress` → `done`, or `blocked`.
- **Blocking**: the `blocked_by: [NNN, …]` list. A ticket is unblocked when every ticket it lists has `status: done`.
- **Comments** append to the bottom of the file under a `## Comments` heading, newest last, each starting with a date.
- **Close**: set `status: done` and append the reason under `## Comments`. Do not delete ticket files.
- Contract changes an agent cannot make go in `harness/proposals/<ticket>-<slug>.md`; the ticket becomes `status: blocked`.

## When a skill says "publish to the issue tracker"

Create a new file `harness/tickets/NNN-<slug>.md` with the next free number in the current phase
(`harness/CURRENT_PHASE`), using the frontmatter above and `status: todo`.

## When a skill says "fetch the issue"

Read `harness/tickets/NNN-*.md`. The user will normally pass the number or the path.

## Wayfinding operations

Used by `/wayfinder`. The **map** is a file with one **child** file per decision ticket, kept apart from implementation tickets.

- **Map**: `harness/wayfinding/<effort>/map.md` (Destination / Notes / Decisions so far / Added so far / Not yet specified / Out of scope).
- **Child ticket**: `harness/wayfinding/<effort>/decisions/NN-<slug>.md`, numbered from `01`, question in the body.
  A `Type:` line records `research`/`prototype`/`grilling`/`task`; a `Status:` line records `claimed`/`resolved`.
- **Blocking**: a `Blocked by: NN, NN` line near the top. Unblocked when every listed file is `resolved`.
- **Frontier**: files in `decisions/` that are open, unblocked and unclaimed; lowest number wins.
- **Claim**: set `Status: claimed` and save before any work.
- **Resolve**: append the answer under `## Answer`, set `Status: resolved`, then add a pointer (gist + link) to the map's Decisions so far.

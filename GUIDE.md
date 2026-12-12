# A guide to harnesses and loops for boooookkkss

This is for you, the owner. It explains what the harness in this repo is, why it's built this way, what happens when
you run it, which models it uses, and what to do when something goes wrong. Read it once before you start; come back
to the "When things go wrong" section as needed.

---

## 1. The problem a harness solves

A Claude Code session is very capable, but it has two limits:

1. **The context window is finite.** Everything the agent reads, writes and runs piles up in one conversation. On a big
   project it fills up. Claude Code then *compacts* (summarises older parts), and detail gets lost. Long sessions also
   drift: the agent forgets a rule from an hour ago, or starts wrapping up too early.
2. **Each new session starts with no memory.** Close the terminal and the next session knows nothing about what happened.

You can't fix these by "prompting better". You fix them with **structure around the agent**: files it reads at
the start, rules it can't break, checks it can't skip, and a loop that gives every piece of work a fresh session.
That structure is the **harness**. The model is the engine; the harness is the car around it.

> The key idea: **the repo is the memory.** Nothing important lives only in a chat. Decisions are in `docs/`, the plan is in
> `harness/tickets/` and `features.json`, and what happened is in `harness/PROGRESS.md` and git history. Any fresh session
> can read those and continue as if it had been there all along.

---

## 2. The parts of this harness

| Part | What it is | Where |
|---|---|---|
| **CLAUDE.md** | Instructions Claude Code loads automatically every session. Root file = project rules; scoped files load only when working in that folder. | `CLAUDE.md`, `app/`, `packages/`, `native/libreader/` |
| **Design docs** | What we're building and why. Agents read the parts they need. | `docs/DESIGN.md`, `docs/CONTEXT.md`, `docs/adr/` |
| **Module specs (contracts)** | The public interface of each part, written *before* it's built. Lets an agent build module B by reading only A's interface. | `docs/modules/`, `native/libreader/include/libreader.h` |
| **Features** | Every user-visible capability with acceptance steps and a `passes` flag. The scoreboard. | `harness/features.json` |
| **Tickets** | One unit of work = one session. Says what to read, what to do, how to verify, what's out of scope. | `harness/tickets/` |
| **Progress log** | Each session appends what it did and what the next session should know. | `harness/PROGRESS.md` |
| **Hooks** | Scripts Claude Code runs automatically around tool use. They enforce rules no matter what the model "decides". | `.claude/hooks/`, wired in `.claude/settings.json` |
| **Subagents** | Separate Claude instances with their own fresh context and role. | `.claude/agents/reviewer.md`, `evaluator.md` |
| **Skills** | Reusable instructions for a kind of task (TDD, debugging, splitting work into tickets…). Come from plugins. | Matt Pocock's skills, the Flutter plugin |
| **MCP server** | A tool bridge. The Dart MCP server lets the agent run the analyzer, tests and inspect the app directly. | Flutter plugin |
| **Slash commands** | Your shortcuts for recurring workflows. | `.claude/commands/` |
| **The loop** | A script that starts one fresh, headless Claude session per ticket. | `harness/loop.sh` |

---

## 3. The three loops

```
OUTER LOOP   per milestone · you          (days)
  │  /milestone-review → evaluator report → you test on laptop + phone → /feedback or /new-phase
  │
  └─ MIDDLE LOOP   per ticket · loop.sh   (10–60 min each)
       │  fresh session: orient → pick ticket → build → verify → reviewer → commit → log → exit
       │
       └─ INNER LOOP   per change · hooks (seconds)
            edit → auto-format + analyze → error? fix immediately
            try to stop → tests failing? not allowed to stop
```

### Inner loop: hooks (seconds)
Runs on every single edit, automatically.
- **After every file edit** (`post-edit.sh`): formats Dart, runs the analyzer on that file. If there's an error, it's
  fed straight back to the agent, which fixes it before moving on. It also refuses any edit to `features.json` other
  than flipping `passes`, so the agent can't quietly "redefine done".
- **Before every shell command** (`git-guard.sh`): blocks `git push`, hard resets, history rewrites, deleting fixtures/docs.
- **When the agent tries to finish** (`stop-gate.sh`): if changed code fails `verify.sh --changed`, it's told to keep working.

Why hooks instead of instructions? Instructions are *suggestions* the model usually follows. Hooks are *guarantees*.
Use instructions for judgement, hooks for rules that must never break.

### Middle loop: one ticket, one fresh session (minutes)
`bash harness/loop.sh` repeatedly runs `claude -p` (headless mode) with `harness/prompts/worker.md`. Each session:

1. **Orients:** reads the end of PROGRESS.md and recent git history, runs `verify.sh` to confirm a green baseline.
2. **Picks** the lowest-numbered unblocked `todo` ticket in the current phase.
3. **Loads only what it needs:** the ticket's "Read first" list and the specs it names. Broad searches go to a subagent
   so the main context stays small.
4. **Builds test-first** (TDD skill): write a failing test, make it pass, clean up.
5. **Verifies:** `verify.sh` green, the ticket's Verify commands pass.
6. **Gets reviewed:** the `reviewer` subagent (fresh context, sceptical, didn't write the code) checks acceptance,
   contracts, test quality and project rules. The worker fixes every MUST-FIX. Up to 3 rounds.
7. **Closes out:** commits, marks the ticket done, flips `passes` only for fully verified features, appends to PROGRESS.md.
8. **Exits** with `LOOP_STATUS: CONTINUE | MILESTONE | BLOCKED`. The script reads that line and decides what to do next.

Then the next session starts **completely fresh**. That's the point: ticket 12 gets the same full attention as ticket 1.

### Outer loop: milestones and you (days)
When the loop reaches a milestone ticket, it stops. You run `/milestone-review` inside `claude`:
- The `evaluator` subagent runs everything (full tests, both builds, each feature's acceptance steps), scores the phase,
  and writes `harness/reviews/M<n>.md` with a short **owner checklist** of things only a human can judge.
- You do that checklist on your laptop and S25+.
- Problems → `/feedback "what you found"` turns them into tickets → run the loop again.
- Happy → `/new-phase` finalises the next phase's specs, generates its tickets, and you run the loop again.

### Why a separate reviewer and evaluator?
A model checking its own work tends to be too generous. A *different* instance with a fresh context and a sceptical
brief catches far more. Reviewer = cheap, every ticket. Evaluator = thorough, once per phase.

---

## 4. Life of a ticket (example)

Ticket `106 · Tracer bullet: show page 1 of an EPUB and a PDF on Windows`:

```
loop.sh  → starts fresh session #14 (model from harness/models.conf for phase 1 = opus)
session  → reads PROGRESS tail: "105 done; ReceivePort dispatch lives in tile_service.dart"
         → verify.sh: green baseline
         → picks 106 (blocked_by 105 = done) → status: in-progress
         → reads reader_ffi spec + app/CLAUDE.md
         → writes integration test (fails) → writes probe screen → test passes
             (post-edit hook caught an unused import on the way; fixed)
         → verify.sh green; runs the ticket's integration test on Windows
         → reviewer: FIX — "probe screen calls layout() on the UI isolate"
         → moves layout to helper isolate → reviewer: PASS
         → commit "T106: Tracer bullet…", ticket done, F-ENG-04 passes=true, PROGRESS entry
         → LOOP_STATUS: CONTINUE
loop.sh  → starts fresh session #15 for ticket 107
```

---

## 5. Your role

| When | You do |
|---|---|
| Once | Install tools (checklist sections 1–2), run the initializer session interactively. |
| Start of each phase | `/new-phase` — answer the few product questions it asks (if any). |
| During a phase | Nothing required. Optionally peek with `/status` or read `harness/PROGRESS.md`. |
| Loop stops BLOCKED | Read the ticket's "Needs owner" section or `harness/proposals/`, decide, set the ticket back to `todo`, rerun. |
| Milestone | `/milestone-review`, do the owner checklist on real devices, then `/feedback` or `/new-phase`. Optionally `git push`. |
| Assets | Mockups + logo before Phase 2; R2 bucket + token before Phase 8. |

You are the **product owner and final QA**, not the programmer. Your most valuable input is taste and real-device testing.

---

## 6. Which models to use

Models are set **per phase** in `harness/models.conf` (read by `loop.sh`), and the evaluator subagent is pinned to Opus.

| Model | Strengths | Use it for |
|---|---|---|
| **Opus** | Deepest reasoning, best at subtle bugs, concurrency, architecture | Phase 1 (C engine, threads, FFI), 5 (anchors), 8 (sync merge), 9 (on-device LLM). `/new-phase`, `/milestone-review`, the evaluator. Hard debugging. |
| **Sonnet** | Fast, strong coder, cheaper | Phases 0, 2, 3, 4, 6, 7, 10: scaffolding, UI components, screens, tests. Most tickets. |
| **Haiku** | Very fast and cheap | Quick lookups and broad searches (Claude Code's built-in Explore agent). Not for writing app code here. |
| **Fable** | The most capable tier, if your plan includes it | Optional: if Opus gets stuck on a genuinely hard native or concurrency problem. Not needed by default. |

Check what your plan offers with `/model` inside `claude`. Override for one run:
```bash
MODEL=opus bash harness/loop.sh      # e.g. a tricky stretch of Phase 3 (tile performance)
```
Interactive sessions (initializer, `/new-phase`, `/milestone-review`, `/feedback`): use **Opus** (`/model opus` first).
These are short but their decisions shape everything after.

**Usage tips:** loops use a lot of tokens. Opus phases burn through usage limits faster. If you hit a limit, the loop
stops with no `LOOP_STATUS`. Just rerun later; it picks up from the files. `MAX_ITERATIONS=5 bash harness/loop.sh`
runs a short batch if you want to watch the first few sessions.

---

## 7. When things go wrong

| Symptom | What it means | Do this |
|---|---|---|
| `LOOP_STATUS: BLOCKED` once | A ticket needs you, or a contract must change | `grep -l "status: blocked" harness/tickets/*.md`, read its "Needs owner" or `harness/proposals/`, decide, set `status: todo`, rerun |
| Two BLOCKED in a row → loop exits | Same as above | Same |
| "no LOOP_STATUS found" | Usage limit, turn limit, or crash | Look at the end of the newest file in `harness/logs/`, rerun |
| The same ticket fails repeatedly | Ticket too big or underspecified | Split it: open `claude`, ask it to split ticket NNN into smaller tickets with the to-tickets skill |
| verify.sh red on a clean tree | A previous session left a broken state | The next worker treats fixing it as its ticket automatically. Rerun the loop |
| Agent did something you dislike | A rule is missing | Add one line to the right `CLAUDE.md` (or a hook if it must never happen again). This is how the harness improves |
| You want to steer mid-phase | | Stop the loop (Ctrl+C), edit tickets/specs, commit, rerun |

**Improving the harness over time:** after each milestone, ask in `claude`: *"Run the retro skill on this phase and
suggest changes to CLAUDE.md, hooks or the worker prompt."* Every rule you add is a mistake that can't repeat.

---

## 8. Glossary of agentic terms

| Term | Meaning |
|---|---|
| **Context window** | Everything the model can "see" at once. Fills up during a session. |
| **Compaction** | Claude Code summarising older context to make room. Useful, but loses detail. |
| **Fresh context** | A new session that starts empty and reads only what it needs. Our default per ticket. |
| **Headless mode** | `claude -p "prompt"`: runs without the interactive UI and exits when done. What the loop uses. |
| **Hook** | A script Claude Code runs on events (before/after a tool, on stop). Deterministic enforcement. |
| **Subagent** | A separate Claude instance with its own context and role, called by the main session. |
| **Skill** | A packaged set of instructions for a kind of task, loaded when relevant. |
| **MCP** | Model Context Protocol: connects the agent to tools (here: the Dart analyzer, test runner, app inspector). |
| **Ralph loop** | Re-feeding the same prompt until a completion condition is met. Our `loop.sh` is the "fresh session" variant; the Ralph plugin is the in-session variant for one stubborn ticket. |
| **Tracer bullet** | A thin slice that runs from start to finish, rather than one layer at a time. |
| **TDD** | Test-driven development: failing test → code → refactor. Gives the agent fast, honest feedback. |
| **Contract** | A frozen interface other modules rely on. Changing it needs your approval (a proposal file). |

---

## 9. From solo to team (for later)

The same harness scales to a team with a few swaps:
- **Tickets → GitHub Issues** (decision record 0007 has the mapping); labels and milestones carry over.
- **Commits on main → a branch + pull request per ticket**, with the reviewer subagent's verdict in the PR body.
- **verify.sh → CI** (GitHub Actions running the same script on every PR).
- **One loop → parallel loops in git worktrees**, one per independent ticket (Matt Pocock's `orchestrate` skill does this).

Learning it solo first means you'll understand every moving part when you do it with others.

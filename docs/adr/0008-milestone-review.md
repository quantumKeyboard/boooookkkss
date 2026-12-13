# ADR 0008 — Autonomous loop, owner reviews at milestones only

**Status:** superseded by ADR 0010 (2026-12-14) · was accepted 2026-12-12

## Decision
Within a phase, `harness/loop.sh` runs one fresh headless Claude Code session per ticket until the phase's milestone
ticket is reached. Quality inside the phase comes from hooks (inner loop), TDD, and a fresh-context reviewer subagent.
At each milestone an evaluator agent produces `harness/reviews/M<n>.md`; the owner tests on real devices and accepts or files feedback tickets.

## Consequences
Low owner effort; risk of drift inside a phase is contained by contracts-first module specs and the evaluator gate.

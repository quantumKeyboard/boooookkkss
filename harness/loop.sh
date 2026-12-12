#!/usr/bin/env bash
# The middle loop: one fresh headless Claude Code session per ticket, until a milestone or a block.
# Usage:  bash harness/loop.sh            (default max 25 sessions)
#         MAX_ITERATIONS=10 bash harness/loop.sh
#         MODEL=opus bash harness/loop.sh
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1

MAX="${MAX_ITERATIONS:-25}"
MAX_TURNS="${MAX_TURNS:-250}"
PHASE="$(cat harness/CURRENT_PHASE)"
if [ -z "${MODEL:-}" ] && [ -f harness/models.conf ]; then
  MODEL="$(grep -E "^${PHASE}=" harness/models.conf | head -1 | cut -d= -f2 | awk '{print $1}')"
fi
MODEL_ARGS=(); [ -n "${MODEL:-}" ] && MODEL_ARGS=(--model "$MODEL")
PROMPT="$(cat harness/prompts/worker.md)"
mkdir -p harness/logs
STAMP="$(date +%Y%m%d-%H%M%S)"
LOG="harness/logs/loop-$STAMP.log"
blocked_streak=0

echo "boooookkkss loop · phase $PHASE · model ${MODEL:-default} · max $MAX sessions · log $LOG"

for i in $(seq 1 "$MAX"); do
  echo -e "\n===== session $i / $MAX · $(date '+%H:%M:%S') =====" | tee -a "$LOG"
  out="$(claude -p "$PROMPT" --permission-mode acceptEdits --max-turns "$MAX_TURNS" "${MODEL_ARGS[@]}" 2>&1 | tee -a "$LOG")"
  status="$(printf '%s' "$out" | grep -oE 'LOOP_STATUS: (CONTINUE|MILESTONE|BLOCKED)' | tail -1 | awk '{print $2}')"

  case "$status" in
    CONTINUE) blocked_streak=0 ;;
    MILESTONE)
      echo -e "\n🏁 Milestone M$(cat harness/CURRENT_PHASE) reached. Next: open claude and run /milestone-review" | tee -a "$LOG"
      exit 0 ;;
    BLOCKED)
      blocked_streak=$((blocked_streak + 1))
      echo "⚠ session reported BLOCKED ($blocked_streak in a row)" | tee -a "$LOG"
      if [ "$blocked_streak" -ge 2 ]; then
        echo -e "\n⛔ Two blocked sessions in a row. Check blocked tickets / harness/proposals/, then rerun." | tee -a "$LOG"
        exit 2
      fi ;;
    *)
      echo "⚠ no LOOP_STATUS found (crash, turn limit or usage limit). Stopping so you can look." | tee -a "$LOG"
      exit 3 ;;
  esac
done
echo -e "\nReached MAX_ITERATIONS=$MAX. Run again to continue." | tee -a "$LOG"

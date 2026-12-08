#!/usr/bin/env bash
# Copy of lane.sh for the cross-model comparison (lane.sh must not be edited while a lane runs it).
# One lane of the jac 0.40 pilot: runs the given Jach task specs one after another with one teacher.
#   lane.sh <lane-name> <port> <spec.json>...    (model per spec comes from model_for below)
# Isolation (see notes in README): the harness itself runs on jac 0.36 with its own cache; every `jac` it spawns
# is jac 0.40 through bin/jac, with a cache (Postgres cluster + runtime) of its own. Tests and browser gates take
# one machine-wide lock (test.lock), so lanes write code in parallel but test one at a time.
set -u
LANE=$1; PORT=$2; shift 2
# One lock for every lane on the machine, whichever worktree it runs from.
TEST_LOCK=${JACH_TEST_LOCK_FILE:-/home/imrui/Documents/Jaseci/JacKnife/.claude/worktrees/jac040-pilot/pilot040/test.lock}
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(dirname "$HERE")
JAC036=/home/imrui/.local/bin/jac; JAC040=/home/imrui/miniforge3/envs/jac040/bin/jac
L=$HERE/lanes/$LANE; mkdir -p "$L/bin" "$L/cache40/pg" "$L/cache36/pg" "$HERE/logs"
[ -d "$L/cache40/pg/dist" ] || cp -r ~/.cache/jac/pg/dist "$L/cache40/pg/" 2>/dev/null
[ -d "$L/cache36/pg/dist" ] || cp -r ~/.cache/jac/pg/dist "$L/cache36/pg/" 2>/dev/null
cat > "$L/bin/jac" <<W
#!/bin/sh
export JAC_CACHE_HOME="$L/cache40" JAC_SERVE_WORKERS=1
exec $JAC040 "\$@"
W
chmod +x "$L/bin/jac"

model_for() {  # $1 = lane, $2 = level
  case "$1" in
    claude) if [ "$2" -le 3 ]; then echo claude-cli:sonnet; else echo claude-cli:opus; fi ;;
    codex)  echo codex-cli:gpt-6-sol ;;
    luna)   echo codex-cli:gpt-6-luna ;;
    solcmp) echo codex-cli:gpt-6-sol ;;  # Sol in the cross-model comparison, on its own lane
    solfix|solmed) echo codex-cli:gpt-6-sol ;;  # Sol after the 2026-12-07 fixes: solfix at low effort, solmed at medium
    solfresh|solsingle) echo codex-cli:gpt-6-sol ;;  # Sol low, task-size limit; solsingle runs JACH_MODE=single (DECISIONS 2026-12-08)
    opus)   echo claude-cli:opus ;;      # one model for every level, for model-vs-model comparisons
    sonnet) echo claude-cli:sonnet ;;   # Sol takes over where Luna stalls (JACH_TEACHER below)
  esac
}
teacher_for() { case "$1" in luna) echo codex-cli:gpt-6-sol ;; *) echo "" ;; esac; }
EFFORT=low; [ "$LANE" = solmed ] && EFFORT=medium
MODE=fresh; [ "$LANE" = solsingle ] && MODE=single
for SPEC in "$@"; do
  # A run directory instead of a spec: resume that run (its project and task list) instead of starting fresh.
  RESUME=""
  if [ -d "$SPEC" ]; then RESUME=$(cd "$SPEC" && pwd); SPEC="$RESUME/spec.json"; fi
  ID=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['id'])" "$SPEC")
  LEVEL=$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['level'])" "$SPEC")
  MODEL=$(model_for "$LANE" "$LEVEL")
  # Rebuilds (level 7) are whole apps with 8-12 tasks: more replies per session and more failures before a stall.
  if [ "$LEVEL" -ge 7 ]; then LIMITS="JACH_MAX_TURNS=80 JACH_MAX_FAILURES=8"; else LIMITS="JACH_MAX_TURNS=40"; fi
  echo "[$(date +%T)] $LANE start $ID level=$LEVEL model=$MODEL${RESUME:+ resume=$(basename "$RESUME")}" | tee -a "$HERE/logs/progress.log"
  t0=$(date +%s)
  ( cd "$REPO" && env $LIMITS ${RESUME:+JACH_RESUME=$RESUME} PATH="$L/bin:$PATH" JAC_CACHE_HOME="$L/cache36" \
      JACH_MODEL_SERVER="$MODEL" JACH_CODEX_EFFORT="$EFFORT" JACH_MODE="$MODE" JACH_PORT="$PORT" JACH_PLAN=1 JACH_TUNED=1 \
      JACH_REFERENCE="$HERE/reference_block.md" JACH_TEST_LOCK="$TEST_LOCK" JACH_RUN_TAG="$LANE" \
      JACH_SHOTS="$HERE/shots/$LANE/$ID" JACH_TEACHER="$(teacher_for "$LANE")" \
      timeout 7200 "$JAC036" run jach/core/cli.jac "$SPEC" ) > "$HERE/logs/$LANE-$ID${RESUME:+-resume}.log" 2>&1
  rc=$?
  R=$(grep -m1 '^RESULT' "$HERE/logs/$LANE-$ID${RESUME:+-resume}.log")
  TK=$(grep -c '"actor": "teacher"' "$(ls -dt "$REPO"/runs/*-"$LANE" 2>/dev/null | head -1)/events.jsonl" 2>/dev/null)
  echo "[$(date +%T)] $LANE done  $ID rc=$rc $(( ($(date +%s)-t0)/60 ))min teacher_events=${TK:-0} | $R" | tee -a "$HERE/logs/progress.log"
  # Luna lane: if the run still did not pass with Sol stepping in, run the same task with Sol alone and say so.
  if [ "$LANE" = luna ] && ! echo "$R" | grep -q "harness=passed browser=passed"; then
    echo "[$(date +%T)] luna stalled on $ID (Luna went in circles even with Sol stepping in); rerunning with Sol" | tee -a "$HERE/logs/progress.log"
    t0=$(date +%s)
    ( cd "$REPO" && env $LIMITS PATH="$L/bin:$PATH" JAC_CACHE_HOME="$L/cache36" \
        JACH_MODEL_SERVER=codex-cli:gpt-6-sol JACH_CODEX_EFFORT="$EFFORT" JACH_PORT="$PORT" JACH_PLAN=1 JACH_TUNED=1 \
        JACH_REFERENCE="$HERE/reference_block.md" JACH_TEST_LOCK="$TEST_LOCK" JACH_RUN_TAG="luna-solretry" \
        JACH_SHOTS="$HERE/shots/luna-solretry/$ID" timeout 7200 "$JAC036" run jach/core/cli.jac "$SPEC" ) > "$HERE/logs/luna-solretry-$ID.log" 2>&1
    echo "[$(date +%T)] luna-solretry done $ID $(( ($(date +%s)-t0)/60 ))min | $(grep -m1 '^RESULT' "$HERE/logs/luna-solretry-$ID.log")" | tee -a "$HERE/logs/progress.log"
  fi
done

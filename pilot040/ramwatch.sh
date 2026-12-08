#!/usr/bin/env bash
# RAM watchdog for the pilot. Every 10 s: used% = 1 - MemAvailable/MemTotal.
#   >= WARN  (default 80): log a WARN line (once per 5 min).
#   >= CRIT  (default 90): stop things in this order, re-checking after each, until below CRIT:
#        1. reference apps (run_*.sh in ~/Documents/Jaseci/reference-apps)   2. codex lane   3. claude lane
# Never touches anything else (other sessions, the desktop). Log: logs/ram.log
WARN=${WARN:-80}; CRIT=${CRIT:-90}
H=$(cd "$(dirname "$0")" && pwd); LOG=$H/logs/ram.log; REF=/home/imrui/Documents/Jaseci/reference-apps
SKIP=" "; q=$$; while [ "$q" -gt 1 ]; do SKIP="$SKIP$q "; q=$(ps -o ppid= -p "$q" | tr -d ' '); done
used() { awk '/MemTotal/{t=$2}/MemAvailable/{a=$2}END{printf "%d", (1-a/t)*100}' /proc/meminfo; }
avail_gb() { awk '/MemAvailable/{printf "%.1f", $2/1048576}' /proc/meminfo; }
log() { echo "[$(date +%T)] $*" | tee -a "$LOG"; }
kill_match() {  # $1 = label, $2 = pattern matched against "cwd cmdline environ"
  n=0
  for p in $(ls /proc | grep -E '^[0-9]+$'); do
    case "$SKIP" in *" $p "*) continue;; esac
    s="$(readlink /proc/$p/cwd 2>/dev/null) $(tr '\0' ' ' 2>/dev/null < /proc/$p/cmdline) $(tr '\0' ' ' 2>/dev/null < /proc/$p/environ)"
    if echo "$s" | grep -qE "$2"; then kill "$p" 2>/dev/null && n=$((n+1)); fi
  done
  log "CRIT action: stopped $1 ($n processes); used now $(used)%"
}
last_warn=0
log "ramwatch start: warn=${WARN}% crit=${CRIT}% used=$(used)% avail=$(avail_gb)GB"
while true; do
  u=$(used)
  if [ "$u" -ge "$CRIT" ]; then
    log "CRIT used=${u}% avail=$(avail_gb)GB"
    kill_match "reference apps" "$REF"; sleep 5
    [ "$(used)" -ge "$CRIT" ] && { kill_match "codex lane" "lanes/codex|lane\.sh codex|JACH_RUN_TAG=codex"; sleep 5; }
    [ "$(used)" -ge "$CRIT" ] && { kill_match "claude lane" "lanes/claude|lane\.sh claude|JACH_RUN_TAG=claude"; sleep 5; }
    [ "$(used)" -ge "$CRIT" ] && log "CRIT still ${u}% after stopping all pilot work: the rest is outside the pilot"
  elif [ "$u" -ge "$WARN" ] && [ $(( $(date +%s) - last_warn )) -ge 300 ]; then
    log "WARN used=${u}% avail=$(avail_gb)GB; top: $(ps -eo rss,comm --sort=-rss | sed -n 2,4p | awk '{printf "%s %dMB, ",$2,$1/1024}')"
    last_warn=$(date +%s)
  fi
  sleep 10
done

#!/usr/bin/env bash
# Stop every process of this pilot (by working directory), then the lanes' Postgres clusters.
H=$(cd "$(dirname "$0")" && pwd); ROOT=$(dirname "$H")
# never kill this script or the shells above it (their command lines contain the path too)
SKIP=" "; q=$$; while [ "$q" -gt 1 ]; do SKIP="$SKIP$q "; q=$(ps -o ppid= -p "$q" | tr -d ' '); done
for p in $(pgrep -f "lane.sh|cli.jac|jac run|codex exec|claude -p|postgres|bun|vite"); do
  case "$SKIP" in *" $p "*) continue;; esac
  c=$(readlink /proc/$p/cwd 2>/dev/null); a=$(tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null)
  case "$c $a" in *"$ROOT"*) kill "$p" 2>/dev/null;; esac
done
sleep 3
for d in "$H"/lanes/*/cache36 "$H"/lanes/*/cache40; do
  [ -f "$d/pg/main/postmaster.pid" ] && kill "$(head -1 "$d/pg/main/postmaster.pid")" 2>/dev/null
done
sleep 2
left=0; for p in $(pgrep -f "lane.sh|cli.jac|jac run|codex exec|claude -p|postgres"); do case "$SKIP" in *" $p "*) continue;; esac; c=$(readlink /proc/$p/cwd 2>/dev/null); a=$(tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null); case "$c $a" in *"$ROOT"*) left=$((left+1));; esac; done
echo "pilot processes left: $left"

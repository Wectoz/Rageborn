#!/usr/bin/env bash
# Paints every alert in alerts.txt that has no folder yet, two at a time, and stops at the
# first Codex usage limit. usage: rest.sh [MODEL]
cd "$(dirname "$0")"
model=${1:-gpt-6.1-terra}
grep -v '^#' alerts.txt | while IFS='|' read -r key title; do
  [ -n "$key" ] && [ ! -f "$key/${key}_modern_side1.png" ] && printf '%s|%s\n' "$key" "$title"
done | while IFS='|' read -r k1 t1 && { IFS='|' read -r k2 t2 || k2=; }; do
  ./run.sh "$k1" "$t1" "$model" & [ -n "$k2" ] && ./run.sh "$k2" "$t2" "$model" &
  wait
  if grep -ql "usage limit" "$k1/codex.log" ${k2:+"$k2/codex.log"} 2>/dev/null; then
    echo "LIMIT: $(grep -ohm1 'try again at [^.]*' "$k1/codex.log" ${k2:+"$k2/codex.log"} | head -1)"; exit
  fi
done
echo "rest.sh finished"

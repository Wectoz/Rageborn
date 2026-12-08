#!/usr/bin/env bash
# Copies the addon into the WoW Forever AddOns folder. --probe also installs the probe,
# which prints every check to chat; without it, an installed probe is removed.
set -e
cd "$(dirname "$0")"
WOW="/mnt/c/Program Files (x86)/World of Warcraft"
DEST="$WOW/_forever_/Interface/AddOns"
[ -d "$DEST" ] || { echo "AddOns folder not found: $DEST" >&2; exit 1; }
for a in Rageborn RagebornProbe; do
  rm -rf "${DEST:?}/$a"
  [ "$a" = Rageborn ] || [ "$1" = --probe ] || continue
  cp -r "$a" "$DEST/$a"
  echo "copied $a"
done

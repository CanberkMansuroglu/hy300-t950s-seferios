#!/usr/bin/env bash
# Undo 10-disable-packages.sh.
# Usage: ./11-enable-packages.sh <group> [group...]     or     ./11-enable-packages.sh all
source "$(dirname "$0")/common.sh"

[ $# -ge 1 ] || { echo "Usage: $0 <group> [group...] | all"; exit 1; }
[ "$1" = "all" ] && set -- launcher-chain core optional google

for g in "$@"; do
  echo "== group: $g"
  for p in $(group_packages "$g"); do
    printf '%-45s ' "$p"
    A shell pm enable "$p" 2>&1 | tr -d '\r' | tail -1
  done
done

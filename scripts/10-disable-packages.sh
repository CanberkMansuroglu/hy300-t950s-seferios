#!/usr/bin/env bash
# Disable package groups (reversible: nothing is uninstalled).
# Usage: ./10-disable-packages.sh core [optional] [google] [launcher-chain]
# Edit packages/<group>.txt first and remove anything you want to keep.
source "$(dirname "$0")/common.sh"

[ $# -ge 1 ] || { echo "Usage: $0 <group> [group...]   groups: core optional google launcher-chain"; exit 1; }

for g in "$@"; do
  if [ "$g" = "launcher-chain" ]; then
    if [ -z "$(custom_jm_home)" ]; then
      echo "REFUSING launcher-chain: no replacement launcher answers HOME.JM yet." >&2
      echo "Run scripts/20-patch-launcher.sh first, or the device will boot to a blank screen." >&2
      exit 1
    fi
    echo "Replacement HOME.JM launcher found: $(custom_jm_home)"
  fi
  echo "== group: $g"
  for p in $(group_packages "$g"); do
    printf '%-45s ' "$p"
    A shell pm disable-user --user 0 "$p" 2>&1 | tr -d '\r' | tail -1
  done
done

echo
echo "Disabled packages now: $(A shell pm list packages -d | wc -l | tr -d ' ')"
echo "Reboot and re-check this number after a few minutes: if it drops, something re-enabled a package."

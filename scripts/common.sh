#!/usr/bin/env bash
# Shared helpers, sourced by the other scripts.
# Set the projector address first:  export PROJ_IP=192.168.x.x
set -euo pipefail

: "${PROJ_IP:?Set PROJ_IP to the projector IP first, e.g.  export PROJ_IP=192.168.1.50}"
DEV="${PROJ_IP}:${PROJ_PORT:-5555}"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# macOS note: if ping works but adb says "No route to host", the terminal app lacks the
# Local Network permission, or the adb server lost it. Fix: `adb kill-server` and retry.
if ! adb connect "$DEV" 2>&1 | grep -q "connected to"; then
  echo "Cannot connect to $DEV. Try: adb kill-server; ping $PROJ_IP" >&2
  exit 1
fi

A() { adb -s "$DEV" "$@"; }

# Print the package names of a group file (packages/<group>.txt), comments stripped.
group_packages() {
  local f="$REPO_DIR/packages/$1.txt"
  [ -f "$f" ] || { echo "Unknown group: $1" >&2; return 1; }
  sed -e 's/#.*//' -e 's/[[:space:]]*$//' "$f" | grep -v '^$'
}

# Components that answer the vendor's HOME.JM intent, excluding the stock ones.
custom_jm_home() {
  A shell cmd package query-activities --brief --components \
      -a android.intent.action.MAIN -c android.intent.category.HOME.JM 2>/dev/null \
    | tr -d '\r' | grep '/' | grep -v -e 'FallbackHome' -e 'com.jm.jmlauncher' || true
}

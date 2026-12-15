#!/usr/bin/env bash
# Read-only. Shows whether this is the same hardware/firmware the guide was written for.
source "$(dirname "$0")/common.sh"

model=$(A shell getprop ro.product.model | tr -d '\r')
echo "Model            : $model"
echo "Android          : $(A shell getprop ro.build.version.release | tr -d '\r')"
echo "Platform         : $(A shell getprop ro.board.platform | tr -d '\r')"
echo "Build type       : $(A shell getprop ro.build.type | tr -d '\r')"
echo "adb identity     : $(A shell id | tr -d '\r' | cut -d' ' -f1)"
echo "Verity           : $(A shell getprop ro.boot.veritymode | tr -d '\r')"
echo "RAM              : $(A shell 'grep MemTotal /proc/meminfo' | tr -d '\r')"
echo "Vendor props     :"
A shell 'getprop | grep -E "ro\.jm\.|persist\.sys\.jm\.|wtv\.brand"' | sed 's/^/    /'
echo "HOME.JM holders  :"
A shell cmd package query-activities --brief --components \
    -a android.intent.action.MAIN -c android.intent.category.HOME.JM | sed 's/^/    /'

case "$model" in
  t950s*) echo; echo "OK: model matches the unit this guide was tested on (t950s_be311)." ;;
  *)      echo; echo "WARNING: model '$model' differs from t950s_be311. Package names, the HOME.JM"
          echo "mechanism and the logo layout may not apply. Go step by step and read before running." ;;
esac

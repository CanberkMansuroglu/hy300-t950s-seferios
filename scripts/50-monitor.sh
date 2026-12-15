#!/usr/bin/env bash
# Passive observation, changes nothing on the device.
# Records for N seconds: listening ports, which process talks to which address,
# DNS names asked (if tcpdump exists on the device), and the top CPU users.
#
# Usage: ./50-monitor.sh [seconds=300] [label=idle]
# Limits: connections are sampled every 5 s (short ones can be missed); DNS capture is
# continuous. A 5-minute idle run will not catch something that phones home once a day.
source "$(dirname "$0")/common.sh"

SECS="${1:-300}"; LABEL="${2:-idle}"
OUT="${OUT_DIR:-$PWD/reports}/$(date +%Y%m%d-%H%M)-$LABEL"; mkdir -p "$OUT"
echo "Output: $OUT  (duration: $SECS s)"

A shell 'netstat -tulnp 2>/dev/null | grep -E "LISTEN|^udp"' > "$OUT/listening.txt"
A shell 'ps -A -o PID,USER,RSS,NAME' > "$OUT/processes.txt"
A shell 'pm list packages -d' | tr -d '\r' | sort > "$OUT/disabled-packages.txt"
A shell 'grep -E "MemTotal|MemAvailable|SwapTotal|SwapFree" /proc/meminfo' > "$OUT/memory.txt"

if A shell 'which tcpdump' | grep -q tcpdump; then
  A shell "timeout $SECS tcpdump -i any -n -l port 53 2>/dev/null" > "$OUT/dns-raw.txt" &
else
  echo "tcpdump not present on device" > "$OUT/dns-raw.txt"
fi

END=$(( $(date +%s) + SECS ))
while [ "$(date +%s)" -lt "$END" ]; do
  # drop listeners, loopback and our own adb session
  A shell 'netstat -tunp 2>/dev/null' | tr -d '\r' \
    | grep -vE 'LISTEN|127\.0\.0\.1|::1|/adbd' | awk 'NR>2 {print $5, $NF}' >> "$OUT/connections-raw.txt"
  A shell 'top -b -n 1 -m 6' | tr -d '\r' | awk '$1 ~ /^[0-9]+$/ {print $NF}' >> "$OUT/cpu-raw.txt"
  printf '\rRemaining: %3d s ' $(( END - $(date +%s) ))
  sleep 5
done
wait; echo

sort "$OUT/connections-raw.txt" | uniq -c | sort -rn > "$OUT/connections.txt"
grep -oE ' (A|AAAA|HTTPS)\? [^ ]+' "$OUT/dns-raw.txt" | awk '{print $2}' | sort | uniq -c | sort -rn > "$OUT/dns.txt" || true
grep -v '^top$' "$OUT/cpu-raw.txt" | sort | uniq -c | sort -rn | head -15 > "$OUT/cpu.txt" || true

echo "== LISTENING";             cat "$OUT/listening.txt"
echo "== WHO TALKED TO WHERE";   head -40 "$OUT/connections.txt"
echo "== DNS NAMES";             head -50 "$OUT/dns.txt"
echo "== MOST OFTEN IN TOP-6 CPU"; cat "$OUT/cpu.txt"

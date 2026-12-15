#!/usr/bin/env bash
# Picture settings through the Amlogic amvecm sysfs nodes.
#   contrast      video layer only (apps using the video plane: SmartTube, tabii, HDMI input)
#   contrast2     post-blend, affects everything including browsers and menus
#   brightness2   post-blend, affects everything
# The Android screen-brightness setting and /sys/class/backlight/aml-bl had NO visible
# effect on the test unit: the LED is not driven from there.
#
# Usage:
#   ./40-picture.sh show
#   ./40-picture.sh set <contrast> <contrast2> <brightness2>         apply now (lost on power-off)
#   ./40-picture.sh persist <contrast> <contrast2> <brightness2>     apply now + at every boot
#   ./40-picture.sh unpersist
# Values used on the test unit: 450 100 45. On that unit contrast2=127 shifted colors to red.
source "$(dirname "$0")/common.sh"

N=/sys/class/amvecm
RC=/system/etc/init/seferios.rc

apply() {
  A shell "echo $1 > $N/contrast; echo $2 > $N/contrast2; echo $3 > $N/brightness2"
}
show() {
  A shell "for f in contrast contrast2 brightness brightness2 saturation_hue_post; do echo \"  \$f = \$(cat $N/\$f)\"; done"
  echo "Boot rule ($RC):"; A shell "cat $RC 2>/dev/null || echo '  (none)'"
}

case "${1:-}" in
  show) show ;;
  set)  [ $# -eq 4 ] || { echo "set needs 3 values"; exit 1; }
        apply "$2" "$3" "$4"; show ;;
  persist)
        [ $# -eq 4 ] || { echo "persist needs 3 values"; exit 1; }
        apply "$2" "$3" "$4"
        # /system is an overlayfs on this firmware (verity already disabled by the vendor),
        # so this file lands in the overlay and the original partition stays untouched.
        A remount
        A shell "cat > $RC <<EOF
# picture settings applied when Android finishes booting
on property:sys.boot_completed=1
    write $N/contrast $2
    write $N/contrast2 $3
    write $N/brightness2 $4
EOF
chmod 644 $RC"
        show ;;
  unpersist) A remount; A shell "rm -f $RC"; echo "Boot rule removed." ;;
  *) sed -n '2,15p' "$0"; exit 1 ;;
esac

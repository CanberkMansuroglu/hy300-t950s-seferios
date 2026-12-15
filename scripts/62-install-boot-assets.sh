#!/usr/bin/env bash
# Install the boot animation and/or the bootloader logo. Backups are taken first.
#
# Usage:
#   ./62-install-boot-assets.sh fetch-logo <out.bmp>     copy the ORIGINAL logo to the computer (read-only)
#   ./62-install-boot-assets.sh animation <bootanimation.zip>
#   ./62-install-boot-assets.sh logo <new-bootup.bmp>
#   ./62-install-boot-assets.sh restore-animation | restore-logo
#
# Risk notes (read docs before running):
#   animation  -> written through the /product overlay; the original stays underneath.
#                 A broken zip only means no animation.
#   logo       -> written IN PLACE to the real odm_ext partition, because u-boot reads the
#                 raw partition and never sees Android's overlay. Size and header are checked
#                 against the original and the script aborts on any mismatch. On the test
#                 unit u-boot continues booting if the logo fails to load, and the separate
#                 `logo` partition (fallback) is never touched. Other firmware builds may
#                 differ: check your own u-boot env first (docs, "Boot logo").
# Backups live in /data/local on the device and are ERASED by a factory reset:
# keep a copy of the original logo on your computer (fetch-logo).
source "$(dirname "$0")/common.sh"

BK=/data/local
MNT=/data/local/odmext
LOGO_REL=logo_files/bootup.bmp
ANIM=/product/media/bootanimation.zip

odm_dev() {  # the real block device behind /mnt/vendor/odm_ext (not the overlay on top of it)
  A shell mount | tr -d '\r' | awk '$3=="/mnt/vendor/odm_ext" && $1 ~ /^\/dev\/block\// {print $1; exit}'
}

write_logo() {  # $1 = file on device to write
  local dev; dev=$(odm_dev)
  [ -n "$dev" ] || { echo "odm_ext block device not found. This firmware differs: stop." >&2; exit 1; }
  A shell "set -e
N=$1; O=$BK/bootup-orijinal.bmp; M=$MNT
[ \"\$(stat -c %s \$N)\" = \"\$(stat -c %s \$O)\" ] || { echo 'STOP: size differs'; exit 1; }
[ \"\$(head -c 70 \$N | sha256sum)\" = \"\$(head -c 70 \$O | sha256sum)\" ] || { echo 'STOP: header differs'; exit 1; }
mkdir -p \$M; mount -t ext4 -o ro $dev \$M
mount -o remount,rw \$M
dd if=\$N of=\$M/$LOGO_REL conv=notrunc bs=1M 2>/dev/null; sync
echo \"written:  \$(sha256sum < \$M/$LOGO_REL | cut -c1-16)\"
echo \"expected: \$(sha256sum < \$N | cut -c1-16)\"
mount -o remount,ro \$M || echo '(could not return to read-only; a reboot fixes it)'
umount \$M || true
echo DONE"
}

backup_logo() {
  local dev; dev=$(odm_dev)
  [ -n "$dev" ] || { echo "odm_ext block device not found. This firmware differs: stop." >&2; exit 1; }
  A shell "set -e
[ -f $BK/bootup-orijinal.bmp ] && { echo 'backup already present'; exit 0; }
mkdir -p $MNT; mount -t ext4 -o ro $dev $MNT
cp $MNT/$LOGO_REL $BK/bootup-orijinal.bmp; chmod 644 $BK/bootup-orijinal.bmp
umount $MNT
[ -f $BK/logo-orijinal.img ] || dd if=/dev/block/by-name/logo of=$BK/logo-orijinal.img 2>/dev/null
ls -la $BK/bootup-orijinal.bmp $BK/logo-orijinal.img"
}

case "${1:-}" in
  fetch-logo)
    [ $# -eq 2 ] || { echo "fetch-logo needs an output path"; exit 1; }
    backup_logo; A pull "$BK/bootup-orijinal.bmp" "$2" ;;
  animation)
    [ -f "${2:-}" ] || { echo "animation needs a zip file"; exit 1; }
    A shell "[ -f $BK/bootanimation-orijinal.zip ] || cp $ANIM $BK/bootanimation-orijinal.zip"
    A remount
    A push "$2" "$ANIM"
    A shell "chmod 644 $ANIM; restorecon $ANIM; unzip -p $ANIM desc.txt"
    echo "Installed. Reboot to see it." ;;
  logo)
    [ -f "${2:-}" ] || { echo "logo needs a bmp file"; exit 1; }
    backup_logo
    A push "$2" "$BK/bootup-new.bmp"
    write_logo "$BK/bootup-new.bmp"
    echo "If 'written' and 'expected' match, reboot to see it." ;;
  restore-animation)
    A remount; A shell "cp $BK/bootanimation-orijinal.zip $ANIM; chmod 644 $ANIM"; echo "Restored." ;;
  restore-logo)
    write_logo "$BK/bootup-orijinal.bmp" ;;
  *) sed -n '2,10p' "$0"; exit 1 ;;
esac

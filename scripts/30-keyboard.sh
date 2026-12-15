#!/usr/bin/env bash
# Remote-less control with a USB keyboard.
#   - maps Esc -> BACK, Home -> HOME, F12 -> TV_INPUT (HDMI source) for ONE keyboard model
#   - optionally selects a physical keyboard layout (e.g. Turkish Q); the TV settings UI
#     of this firmware has no screen for that
# Both live under /data, survive reboots, and are lost on factory reset.
#
# Usage: ./30-keyboard.sh <vendor_hex> <product_hex> [layout]
#   Find the ids with:  adb shell dumpsys input | grep -B8 KeyLayoutFile | grep Identifier
#   Example (Logitech MX Keys via USB receiver, Turkish Q):  ./30-keyboard.sh 046d 408a turkish
#   Layout names come from com.android.inputdevices: turkish, turkish_f, german, french, ...
source "$(dirname "$0")/common.sh"

[ $# -ge 2 ] || { sed -n '2,13p' "$0"; exit 1; }
VID=$(echo "$1" | tr 'A-F' 'a-f'); PID=$(echo "$2" | tr 'A-F' 'a-f'); LAYOUT="${3:-}"
KL="/data/system/devices/keylayout/Vendor_${VID}_Product_${PID}.kl"

A shell "mkdir -p /data/system/devices/keylayout && \
  sed -e 's/^key 1 .*/key 1     BACK/' -e 's/^key 102 .*/key 102   HOME/' -e 's/^key 88 .*/key 88    TV_INPUT/' \
      /system/usr/keylayout/Generic.kl > $KL && \
  chown -R system:system /data/system/devices && chmod 755 /data/system/devices /data/system/devices/keylayout && \
  chmod 644 $KL && restorecon -R /data/system/devices && grep -E '^key (1|88|102) ' $KL"
echo "Key layout written: $KL  (unplug and replug the keyboard receiver)"

if [ -n "$LAYOUT" ]; then
  if ! A shell "unzip -l \$(pm path com.android.inputdevices | sed 's/package://')" | grep -q "keyboard_layout_${LAYOUT}.kcm"; then
    echo "Layout '$LAYOUT' not found in com.android.inputdevices" >&2; exit 1
  fi
  # Android keys the stored layout by decimal vendor/product id.
  V=$((16#$VID)); P=$((16#$PID))
  A shell "cat > /data/system/input-manager-state.xml <<EOF
<?xml version=\"1.0\" encoding=\"utf-8\" standalone=\"yes\" ?>
<input-manager-state>
<input-devices>
<input-device descriptor=\"vendor:$V,product:$P\">
<keyboard-layout descriptor=\"com.android.inputdevices/com.android.inputdevices.InputDeviceReceiver/keyboard_layout_${LAYOUT}\" current=\"true\" />
</input-device>
</input-devices>
</input-manager-state>
EOF
chown system:system /data/system/input-manager-state.xml; chmod 600 /data/system/input-manager-state.xml; restorecon /data/system/input-manager-state.xml"
  echo "Keyboard layout '$LAYOUT' stored for vendor:$V product:$P. It is read at boot: reboot to apply."
  echo "NOTE: this overwrites any existing input-manager-state.xml (none existed on the test unit)."
fi

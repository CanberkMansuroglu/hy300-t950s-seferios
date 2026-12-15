# Day-to-day shortcuts for the computer (zsh or bash). Add to your shell profile:
#   export PROJ_IP=192.168.x.x
#   source /path/to/hy300-t950s-seferios/shell/aliases.zsh
#
#   projeksiyon [value]   set video-layer contrast now (default 450; 0 = stock)
#   hdmi                  switch to the HDMI input (same as the remote's "source" key)
#   projeksiyon-home      bring up the home screen if it ever fails to appear
#
# Tip (macOS): ping works but adb says "No route to host"  ->  adb kill-server, then retry.

_proj_adb() {
  : "${PROJ_IP:?Set PROJ_IP to the projector IP}"
  adb connect "${PROJ_IP}:5555" >/dev/null
  adb -s "${PROJ_IP}:5555" "$@"
}

projeksiyon() {
  _proj_adb shell "echo ${1:-450} > /sys/class/amvecm/contrast" && echo "Kontrast: ${1:-450}"
}

hdmi() {
  _proj_adb shell input keyevent 178 && echo "HDMI"
}

projeksiyon-home() {
  _proj_adb shell am start -n com.tvlauncher/.MainActivity
}

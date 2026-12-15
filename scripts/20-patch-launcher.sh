#!/usr/bin/env bash
# Make a clean launcher the real system home on this firmware.
#
# The vendor patched Android so that the Home key and boot look for
#   android.intent.category.HOME.JM
# instead of the standard HOME category. Only com.jm.jmlauncher declares it, so no
# normal launcher is ever chosen. This script adds that category to the open-source
# "TV Launcher" (com.tvlauncher, GPL-3.0, from F-Droid), re-signs it and installs it.
#
# Needs on the computer: apktool, a JDK, Android build-tools (zipalign, apksigner).
#   export ANDROID_BUILD_TOOLS=~/Library/Android/sdk/build-tools/<version>   (or the Linux path)
# The APK is signed with your local debug keystore, so F-Droid updates will not install
# over it. To update, run this script again with the new release.
source "$(dirname "$0")/common.sh"

PKG=com.tvlauncher
BT="${ANDROID_BUILD_TOOLS:?Set ANDROID_BUILD_TOOLS to your build-tools directory}"
KS="${KEYSTORE:-$HOME/.android/debug.keystore}"
KS_PASS="${KEYSTORE_PASS:-android}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

for t in apktool curl python3; do command -v "$t" >/dev/null || { echo "Missing tool: $t" >&2; exit 1; }; done
[ -x "$BT/zipalign" ] && [ -x "$BT/apksigner" ] || { echo "zipalign/apksigner not found in $BT" >&2; exit 1; }
[ -f "$KS" ] || { echo "Keystore not found: $KS" >&2; exit 1; }

code=$(curl -fsS "https://f-droid.org/api/v1/packages/$PKG" \
        | python3 -c "import sys,json; print(json.load(sys.stdin)['suggestedVersionCode'])")
echo "F-Droid version code: $code"
curl -fL -o "$WORK/orig.apk" "https://f-droid.org/repo/${PKG}_${code}.apk"

apktool d -f "$WORK/orig.apk" -o "$WORK/src" >/dev/null
perl -0pi -e 's#(<category android:name="android.intent.category.HOME"\s*/>)#$1<category android:name="android.intent.category.HOME.JM"/>#' \
  "$WORK/src/AndroidManifest.xml"
n=$(grep -c 'HOME\.JM' "$WORK/src/AndroidManifest.xml" || true)
[ "$n" = "1" ] || { echo "Manifest patch failed (matches: $n). The app's manifest layout may have changed." >&2; exit 1; }

apktool b "$WORK/src" -o "$WORK/unsigned.apk" >/dev/null
"$BT/zipalign" -f -p 4 "$WORK/unsigned.apk" "$WORK/aligned.apk"
"$BT/apksigner" sign --ks "$KS" --ks-pass "pass:$KS_PASS" --key-pass "pass:$KS_PASS" \
  --out "$WORK/patched.apk" "$WORK/aligned.apk"

# Signature differs from the F-Droid build, so a previous install must be removed first.
A uninstall "$PKG" >/dev/null 2>&1 || true
A install "$WORK/patched.apk"

echo "HOME.JM holders now:"
A shell cmd package query-activities --brief --components \
    -a android.intent.action.MAIN -c android.intent.category.HOME.JM | sed 's/^/    /'

cat <<'EOF'

Next:
  1. Disable the stock chain:   ./10-disable-packages.sh launcher-chain
  2. Press Home: the new launcher must appear.
  3. Reboot and confirm it comes up by itself.
If the screen stays blank after boot, adb still works:
  adb shell am start -n com.tvlauncher/.MainActivity
  ./11-enable-packages.sh launcher-chain
EOF

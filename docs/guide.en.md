# Guide: HY300 (Amlogic t950s_be311)

[Türkçe](rehber.md)

This is the tidied record of what was done on one device in one night. Each section says what was observed first, then what was done. Things that were tried and did not work are kept, because they save you the same detours.

In the commands `$PROJ_IP` is the projector's IP address: `export PROJ_IP=192.168.x.x`.

## 1. The device

| | |
|---|---|
| `ro.product.model` | `t950s_be311` |
| Platform | Amlogic `txhd2`, DroidLogic layer |
| Android | 13, `userdebug` build |
| RAM | 1 GB (`MemTotal` 980576 kB) |
| Panel | 1280×720 |
| Vendor properties | `ro.jm.board.name=X10T`, `ro.jm.model.name=C201`, `persist.sys.wtv.brand=Jiumao` |
| ADB | Open on the network, `adb shell id` → `uid=0(root)` |
| Verification | `ro.boot.veritymode=disabled`, `verifiedbootstate=orange`, `/system`, `/vendor`, `/product` on overlayfs |

The last two rows matter: verification is off from the factory and the system partitions are writable through an overlay. That is what makes the persistent changes in this guide possible.

## 2. Connecting

Developer options did not need to be enabled. ADB was already on:

```
adb connect $PROJ_IP:5555
adb devices          # should say "device"
```

**macOS trap:** if `ping` works but `adb connect` says "No route to host", the projector is fine. The terminal app lacks the *System Settings → Privacy & Security → Local Network* permission, or the adb server lost it. Grant it and restart the terminal. When the same error came back hours later, `adb kill-server` followed by a reconnect was enough. (If the ADB service were really off, the error would be "Connection refused".)

**scrcpy:** `scrcpy` mirrors the projector on the computer and lets you drive it with mouse and keyboard. It is the most comfortable option without a remote. `Cmd/Ctrl+H` is Home, `Cmd/Ctrl+B` is Back. Type secrets here instead of using `adb shell input text`, which would leave them in shell history.

## 3. Control without a remote

With a USB keyboard the arrow keys and Enter work, but:

- Esc and Home do nothing, and Android's `Meta+Enter`, `Meta+H`, `Meta+Backspace` shortcuts do not work either.
- The F keys are vendor shortcuts (F10 opened Miracast on this unit).
- The keyboard is treated as US layout and the TV settings have no screen to choose a physical keyboard layout (`android.settings.HARD_KEYBOARD_SETTINGS` does not resolve).

The fix is two files under `/data` for that specific keyboard. Both survive reboots:

```
adb shell dumpsys input | grep -B8 KeyLayoutFile | grep Identifier   # vendor and product ids
scripts/30-keyboard.sh 046d 408a turkish
```

1. **Key layout** (`/data/system/devices/keylayout/Vendor_XXXX_Product_XXXX.kl`): a copy of `Generic.kl` with three lines changed: Esc → `BACK`, Home → `HOME`, F12 → `TV_INPUT`. Takes effect after replugging the receiver.
2. **Keyboard language** (`/data/system/input-manager-state.xml`): Android stores this keyed by the decimal vendor and product id (for example `vendor:1133,product:16522`). Writing the file by hand and rebooting gave a working Turkish Q layout.

Note: until the home screen change in §6 is done, the `HOME` key goes to the vendor's home screen.

## 4. Brightness

**Symptom:** the home screen is bright, YouTube and HDMI are clearly dimmer.

**What did not help:**

| Tried | Result |
|---|---|
| `settings put system screen_brightness 255` (and 100) | No change |
| `/sys/class/backlight/aml-bl/brightness` (reads 24/255; wrote 1, 64, 128) | No change. The LED is not driven from here |
| Disabling HDR10/HLG manually in advanced display settings | No noticeable change |
| The DroidLogic quick-settings panel (`ShortCutActivity`) | Does not open over an app |
| `persist.vendor.sys.aipq` | Already `false` |

A full-white video was dim too, so this was not dynamic dimming but the processing of the video layer. On Amlogic, menus (OSD) and video are separate layers.

**What worked:** the nodes under `/sys/class/amvecm/`.

| Node | Affects | Value used |
|---|---|---|
| `contrast` | The video layer only (SmartTube, tabii; for HDMI see below) | 450 |
| `contrast2` | After the layers are blended, so everything including browsers and menus | 100 |
| `brightness2` | Everything | 45 |

Observations:

- `contrast` at −500 darkened the picture, 0 is the default, 250–700 got progressively brighter. Above 500 a little highlight detail started to clip.
- A full-white screen shows no contrast difference (white is already at the ceiling). Test with a normal scene.
- Video playing in a browser (WebView) was **not** affected by `contrast` or `brightness`, because it does not use the video layer. Only the nodes ending in `2` changed it.
- `contrast2=127` shifted colors toward red. 100 was fine.
- `saturation_hue_post` (`"30 0"`) was tried; the default looked better.
- The `gamma` and `wb` nodes print no usage text and were not tried. Gamma is probably the right tool for dark content.

These settings do not make the LED emit more light. They brighten the signal. The gain is real but limited.

**Persistence:** `/sys` values reset when power is cut. An `init` rule was added under `/system/etc/init/` (through the overlay, without touching the original partition):

```
on property:sys.boot_completed=1
    write /sys/class/amvecm/contrast 450
    write /sys/class/amvecm/contrast2 100
    write /sys/class/amvecm/brightness2 45
```

```
scripts/40-picture.sh set 450 100 45       # try
scripts/40-picture.sh persist 450 100 45   # also apply at boot
```

`dmesg` showed the rule being processed 33 seconds into boot.

**Not verified:** the effect of these settings on the HDMI input was not tested with a real signal.

## 5. Package cleanup

Nothing was uninstalled. `pm disable-user --user 0 <package>` stops and hides an app, `pm enable <package>` brings it back.

The packages are split into four groups under `packages/`:

| Group | Contents | Note |
|---|---|---|
| `core.txt` | Ad player, vendor stores, over-privileged vendor services, OTA | Disabling broke nothing |
| `optional.txt` | Apps that are useless on a projector or were replaced, Bluetooth | Remove what you use from the list |
| `google.txt` | Play services, GSF, Play Store | Biggest memory saving, biggest cost |
| `launcher-chain.txt` | `com.jm.jmlauncher`, `com.htc.htclauncherhighenglishd08` | **Only after §6** |

```
scripts/10-disable-packages.sh core optional
```

Things to know:

- **A package that came back.** `com.overseas.store.appstore` was found enabled again after being disabled, with no user action. At that point the vendor services holding install/delete permissions were still enabled. Which one did it was not determined, but once those were disabled too, no package came back. After disabling, reboot and re-check `pm list packages -d | wc -l` a few minutes later.
- **Bluetooth.** `svc bluetooth disable` lasts only until the next boot; the system turns it back on every time. To keep it off the `com.android.bluetooth` package was disabled. The system tolerated that. Leave it alone if you use Bluetooth audio.
- **Auto keystone** (`com.softwinner.tcorrection`) holds about 100 MB in two processes and uses CPU when idle. It was left on because the unit is moved around.
- With **Play services** disabled, SmartTube and tabii kept working with no warnings. The Play Store is unavailable; apps are installed with `adb install`.

Result: 37 stock packages, plus one launcher that was tried and dropped, 38 disabled packages in total.

## 6. Home screen and HOME.JM

This is the most original part of the guide.

**Symptoms:**

- With `com.jm.jmlauncher` disabled the device stayed on the boot screen. `adb` worked, `dumpsys activity` showed `com.android.tv.settings/.system.FallbackHome` on top, and `logcat` kept printing `User unlocked but no home`.
- Installing another launcher and making it the default with `cmd package set-home-activity` did nothing. The Home key still went to the old home screen.
- Even when the new launcher was the only candidate, boot still stayed on the fallback screen.

**Cause:** the intent started when Home is pressed, from `logcat`:

```
START u0 {act=android.intent.action.MAIN cat=[android.intent.category.HOME.JM] ...}
```

The vendor modified the Android framework: the system looks for the home screen using `android.intent.category.HOME.JM`, not the standard `HOME` category. On the stock system only two components carry it:

```
adb shell cmd package query-activities --brief --components \
  -a android.intent.action.MAIN -c android.intent.category.HOME.JM
# com.jm.jmlauncher/.Launcher
# com.android.tv.settings/.system.FallbackHome
```

`JmLauncher.apk` is a 25 KB trampoline (7 KB of code). It steps in at boot and on the Home key and starts the real home screen (`com.htc.htclauncherhighenglishd08`). With the real home screen disabled, jmlauncher stayed stuck on its own screen ("Smart Projector").

**Fix:** add the same category to the manifest of a clean launcher.

```
export ANDROID_BUILD_TOOLS=~/Library/Android/sdk/build-tools/<version>
scripts/20-patch-launcher.sh
scripts/10-disable-packages.sh launcher-chain
```

The script downloads [TV Launcher](https://f-droid.org/packages/com.tvlauncher/) from F-Droid (GPL-3.0, about 1 MB), unpacks it with `apktool`, adds a `HOME.JM` line next to the `HOME` category, repacks, signs with the local debug key and installs it. After that the Home key and boot go straight to the new launcher.

The cost: the signature changes, so F-Droid updates cannot install over this copy. Run the script again to update.

**If you get stuck:** adb works even when the screen is blank.

```
adb shell am start -n com.tvlauncher/.MainActivity     # bring up the home screen by hand
scripts/11-enable-packages.sh launcher-chain            # restore the stock chain
```

Rough memory comparison (the `ps` RSS column, which also counts shared memory): the stock chain was jmlauncher 66 MB + htclauncher 103 MB + its downloader service 60 MB. TV Launcher is one process at 87–100 MB. Projectivy Launcher was also tried and held 127 MB while still on its setup screen.

## 7. HDMI input

The HDMI tile on the stock home screen was not an app but a shortcut that starts this chain (read from `logcat` while pressing the tile):

```
com.android.tv.action.VIEW_INPUTS → com.droidlogic.tv.settings/.TvSourceActivity
                                  → com.droidlogic.android.tv/com.android.tv.MainActivity
```

All three of these worked without the stock home screen:

```
adb shell input keyevent 178       # KEYCODE_TV_INPUT, the most practical
adb shell am start -a com.android.tv.action.VIEW_INPUTS -n com.droidlogic.tv.settings/.TvSourceActivity
adb shell am start -a android.intent.action.VIEW \
  -d "content://android.media.tv/passthrough/com.droidlogic.tvinput%2F.services.Hdmi1InputService%2FHW5" \
  -n com.droidlogic.android.tv/com.android.tv.MainActivity
```

The key layout from §3 makes F12 send `TV_INPUT`. The `hdmi` command in `shell/aliases.zsh` sends the same key. Do not disable `com.droidlogic.tvinput`, `com.droidlogic.tv.settings` or `com.droidlogic.android.tv`: HDMI depends on them.

This was tested against the "no signal" screen, not with a real source.

## 8. Apps

- **SmartTube** (instead of the official YouTube app): from its GitHub releases with `adb install`. Settings: 720p (the panel is 720p anyway), 30 fps for music and ambience, VP9, AV1 off, low video buffer, card previews off. Works without Play services.
- **TV Bro** (browser): the `generic-geckoExcluded` file from its GitHub releases. It uses the system WebView, so it is light (4 MB). The GeckoView builds are heavy for this device.
- Watching video in a browser is the heaviest thing this 1 GB device does. Go full screen and pick 720p where the site allows it.

Other small settings:

```
adb shell settings put global window_animation_scale 0.5
adb shell settings put global transition_animation_scale 0.5
adb shell settings put global animator_duration_scale 0.5
```

## 9. Boot visuals

There are two separate layers at boot, stored in different places.

### Boot animation

`/product/media/bootanimation.zip`. Its `desc.txt` reads `1280 720 10` and the frames are JPEG. It was replaced through the overlay; the original stays underneath.

```
cd scripts
python3 60-bootanimation.py /tmp/bootanimation.zip
./62-install-boot-assets.sh animation /tmp/bootanimation.zip
```

Zip entries must be stored uncompressed. The script takes care of that.

Note: in the first version installed on the device the background faded in during the first frames. The version in this repository draws the background at full strength from the start, to avoid a dip when the static logo hands over. That small difference was not re-tested on the device.

### Bootloader logo

The static picture shown before Android. From the u-boot environment (`strings /dev/block/by-name/env`):

```
load_bmp_logo_base=if rdext4pic ${board_logo_part} $loadaddr; then bmp display $logoLoadAddr;
                   else if imgread pic logo bootup $loadaddr; then bmp display $bootup_offset; fi; fi;
board_logo_part=odm_ext
ext4LogoPath=/logo_files/bootup.bmp
ext4LogoSz=1c2048
```

So the logo is read first from an ordinary file on the `odm_ext` partition, with the Amlogic resource pack (`AML_RES!`) in the `logo` partition as the fallback. If both reads fail the script carries on without a logo.

Three things to watch:

1. **The size is fixed.** `ext4LogoSz` = 1,843,272 bytes. The new file must have the same size and BMP layout (on this unit 1280×720, 16-bit RGB565, bottom-up, 70-byte header).
2. **Writing to the overlay does nothing.** `/mnt/vendor/odm_ext` is overlay-mounted in Android. u-boot reads the real ext4 partition underneath. The file was written to the real partition, same size, in place (`dd conv=notrunc`).
3. **Check your own u-boot environment first.** If another firmware build has a different script (one that stops when the logo fails), the risk is different.

```
cd scripts
./62-install-boot-assets.sh fetch-logo /tmp/bootup-orig.bmp   # copy the original to the computer (backup)
python3 61-bootlogo.py /tmp/bootup-orig.bmp /tmp/bootup-new.bmp
# /tmp/bootup-new.bmp and its .preview.png must look identical
./62-install-boot-assets.sh logo /tmp/bootup-new.bmp
```

`61-bootlogo.py` keeps the original header byte for byte and replaces only the pixels. The install script aborts without writing if the size or header differs, and compares checksums after writing. The `logo` partition was never touched.

Design: the static logo shows stars, corner brackets and a waiting cursor. The animation takes over with the same sky and types the name letter by letter. To change the text, edit `BRAND` and `GLYPHS` in `scripts/pixelart.py`.

## 10. Measurements

The figures below were taken under different conditions and are not a like-for-like comparison.

| When | Condition | `MemAvailable` | Swap in use |
|---|---|---|---|
| Start | YouTube playing | 227 MB | 308 MB / 605 MB |
| After the first cleanup (9 packages) | Home screen, SmartTube in the background | 379 MB | 250 MB |
| End (36 packages) | 1 minute after boot, idle | 362 MB | 93 MB |

A fair before/after needs a measurement in the final state while a video is playing, after at least ten minutes of use. That was not done.

Other observations: Android boot (`sys.boot_completed`) takes about 33 seconds. Subjectively, menus and boot became clearly faster.

Five-minute idle network observation after the cleanup (`scripts/50-monitor.sh`):

- The only listening TCP port was 5555 (`adbd`). The rest were mDNS and DHCP.
- All established connections went to addresses that appear to belong to Google: `com.google.android.gms`, `com.android.vending`, `com.android.remoteprovisioner`.
- One DNS query: `play.googleapis.com`.

The same measurement was not taken before the cleanup, so there is no "before" picture for the network.

## 11. Undo

| Change | Undo |
|---|---|
| Disabled packages | `scripts/11-enable-packages.sh all` |
| Home screen | `11-enable-packages.sh launcher-chain`, then `adb uninstall com.tvlauncher` |
| Key layout | `adb shell rm /data/system/devices/keylayout/Vendor_*.kl` |
| Keyboard language | `adb shell rm /data/system/input-manager-state.xml`, reboot |
| Picture rule | `scripts/40-picture.sh unpersist` |
| Animation scale | Set the three settings to `1` |
| Boot animation | `scripts/62-install-boot-assets.sh restore-animation` |
| Bootloader logo | `scripts/62-install-boot-assets.sh restore-logo` |

Backups live on the device under `/data/local/` (`bootanimation-orijinal.zip`, `bootup-orijinal.bmp`, `logo-orijinal.img`). A factory reset erases them, so keep a copy of the original logo on your computer.

## 12. Not done and unknown

- Contrast and the F12 key on the HDMI input with a real signal.
- The `gamma` and white-balance nodes.
- Long-running network observation and a before-cleanup comparison.
- Code-level review of the vendor system apps ([findings](findings.en.md)).
- Linux or a custom ROM. Every HY300 project found targets the Allwinner H713 variant. Nothing ready-made was found for this Amlogic variant.

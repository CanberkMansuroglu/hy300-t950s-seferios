# HY300 (Amlogic t950s) cleanup and tuning guide

[Türkçe](README.md)

Notes on making an Amlogic-based variant of the cheap "HY300" projector (`t950s_be311`, Android 13) usable without its remote, using only ADB: fixing dim video, disabling the bundled adware and vendor services, replacing the home screen the vendor locked in place, and customizing the boot visuals.

![A frame of the boot animation](assets/boot-animation-frame.jpg)

> **Read this first.** Everything here was tried on one device. Completely different hardware is sold under the name "HY300" (Allwinner H713, Rockchip RK3326, Amlogic). This guide covers only the Amlogic `t950s_be311`. On another variant it will not work and some steps can do damage. Anything you do is your own responsibility.

## Is this your device?

```
adb connect <projector-ip>:5555
adb shell getprop ro.product.model          # t950s_be311
adb shell getprop ro.board.platform         # txhd2
adb shell getprop ro.build.version.release  # 13
```

Or `export PROJ_IP=<ip>` and run `scripts/01-check-device.sh`.

## What was solved

| Problem | Fix | Where |
|---|---|---|
| Video looks dim compared with the home screen | Amlogic `amvecm` contrast and brightness nodes, applied at every boot | [Guide §4](docs/guide.en.md#4-brightness) |
| No remote | Home / Back / HDMI keys on a USB keyboard, keyboard language, `scrcpy` | [§3](docs/guide.en.md#3-control-without-a-remote) |
| Ad player, vendor stores, over-privileged services | 38 packages disabled with `pm disable-user` (reversible) | [§5](docs/guide.en.md#5-package-cleanup) |
| The home screen cannot be replaced; disabling the stock one leaves a blank screen | The vendor uses a private `HOME.JM` category. It was added to an open-source launcher | [§6](docs/guide.en.md#6-home-screen-and-homejm) |
| The new home screen has no HDMI tile | The source key (`keyevent 178`) bound to a keyboard key and a shell shortcut | [§7](docs/guide.en.md#7-hdmi-input) |
| "Smart Projector" at boot | Custom boot animation and bootloader logo | [§9](docs/guide.en.md#9-boot-visuals) |

What was found on the device, and what is and is not proven: [docs/findings.en.md](docs/findings.en.md).

## Quick start

Needed: `adb`, optionally `scrcpy`. For the launcher patch: `apktool`, a JDK and Android build-tools. For the boot visuals: Python with Pillow.

```
export PROJ_IP=192.168.x.x
scripts/01-check-device.sh                    # read-only check
scripts/40-picture.sh persist 450 100 45      # brightness, persistent
scripts/30-keyboard.sh 046d 408a turkish      # use your own keyboard ids and layout
scripts/10-disable-packages.sh core           # read packages/core.txt first
scripts/20-patch-launcher.sh                  # home screen that answers HOME.JM
scripts/10-disable-packages.sh launcher-chain # only after the patched launcher is installed
```

Read the [guide](docs/guide.en.md) for the order and the reasoning. The scripts are a tidy form of the steps described there, not something to run blind.

## Layout

```
docs/rehber.md, docs/guide.en.md        step-by-step guide
docs/bulgular.md, docs/findings.en.md   what is on the device, evidence and limits
packages/*.txt                          disabled packages, grouped and annotated
scripts/                                scripts (numbers show the suggested order)
shell/aliases.zsh                       daily shortcuts: projeksiyon, hdmi
```

## Security notes

- This device ships with **unauthenticated root ADB open on the network** (TCP 5555). Anyone on the same network can fully control it. Use it only on a network you trust, ideally a guest network.
- Do not sign in with your main Google account.
- Disabling packages lowers the risk. It does not make the device trustworthy: the vendor modified the Android framework itself.

## Undo

No package was uninstalled. `scripts/11-enable-packages.sh all` re-enables everything. Undo steps for the other changes: [Guide §11](docs/guide.en.md#11-undo). A factory reset erases everything under `/data` (keyboard files, backups).

## More

Short write-up and screenshots: [canberkmansuroglu.com/en/workshop/projektor](https://canberkmansuroglu.com/en/workshop/projektor/)

## License

Scripts and documents are [MIT](LICENSE). The repository contains no third-party APKs and no vendor artwork. `scripts/20-patch-launcher.sh` downloads the GPL-3.0 [TV Launcher](https://f-droid.org/packages/com.tvlauncher/) from F-Droid and patches it on your own machine.

# Findings: what is in the factory software

[Türkçe](bulgular.md)

This document lists what was observed in the device's factory software, how each item was observed, and what those observations do and do not prove. One device was examined (`t950s_be311`, Android 13), using tools on the device itself (`dumpsys`, `logcat`, `strings`, `unzip`). No code was decompiled.

## Summary

What can be documented:

1. Unauthenticated root ADB is open on the network.
2. An ad player is preinstalled as a user app. It contains endpoints that register the device with an ad platform and fetch an "update config" over plain HTTP.
3. The stock home screen pulls its content from a vendor server over plain HTTP, and contains code that reports to a Chinese analytics service and a framework that can patch code at run time (Tencent Tinker).
4. Several vendor system apps hold silent package install/delete, accessibility-service and start-at-boot permissions.
5. The vendor changed how Android chooses the home screen. With the vendor's trampoline app disabled, the device cannot reach a home screen.
6. A disabled vendor store became enabled again with no user action.

What cannot be documented:

- That this software downloads a malicious payload or steals personal data. What was observed is capability and infrastructure, not the act.
- Exactly what data is sent to the servers and what they return.

For that reason this document says "preinstalled adware, remote-configuration infrastructure and over-privileged vendor services", not "malware". An independent [user report](https://www.reddit.com/r/AndroidQuestions/comments/1j82ice/) describes the same model as shipping with an "infected" stock ROM. Some of what it describes (apps holding very broad permissions) was seen here too, on the vendor apps. Some of it (many open ports, suspicious outbound traffic) was not seen on this unit in a short observation made after the cleanup. No network observation was made before the cleanup.

## 1. Open root ADB

```
adb connect <ip>:5555      # developer options did not need to be enabled
adb shell id               # uid=0(root) gid=0(root) ...
adb shell getprop ro.build.type     # userdebug
adb shell getprop ro.debuggable     # 1
```

In `netstat -tulnp`, `adbd` listens on 5555 on all interfaces. Any device on the same network can connect with full privileges. In addition `ro.boot.veritymode=disabled` and the system partitions are writable through overlayfs, so changes can be made persistent.

## 2. Ad player

Package: `com.jiumao.screen.systemadplayer` (under `/data/app`, so not on the system partition: a preinstalled user app).

Plain-text addresses in its code:

```
http://api.360mads.com/api/device/activation
http://api.360mads.com/api/device/getUpdateConfig?versionCode=
```

Alongside them, addresses of Google's ad SDKs (`googleads.g.doubleclick.net`, `pagead2.googlesyndication.com`, `imasdk.googleapis.com`).

Before the cleanup, a box labelled "AD" was seen on the screensaver. Which package drew it was not determined. In later checks the screensaver was Android's own `com.android.dreams.basic`. That the ad box is gone was not separately verified.

## 3. Stock home screen

Package: `com.htc.htclauncherhighenglishd08` (`/system/app/HTCLauncher`). The "htc" in the name does not appear to be related to the company HTC.

Plain-text addresses:

```
http://txy.jiumaoos.com:8089/api/desk/getData
http://txy.jiumaoos.com:8089/api/language/getList
http://otyfastapi.dangsfly.com/v1/weather?type=1
https://errlog.umeng.com/api/crashsdk/logcollect
```

Lines it wrote to `logcat` on start:

```
BaseRequest: {"app_version":"250808","isProjector":"false","channel":"barrel950gg_jiumaoos","model":"SMART TV","pkg":"com.htc.htclauncherhighenglishd08","chipId":""}
Tinker.TinkerLoader: tryLoadPatchFiles:patch dir not exist:/data/user/0/com.htc.htclauncherhighenglishd08/tinker
```

The first shows the home screen preparing device information for a server request. The second shows Tinker is active and that no patch was installed at that moment. There is also a file-download service running in its own process (`com.liulishuo.filedownloader`).

The code contains a link to an `.apk` dated 2017 (`cdn.llscdn.com/.../LLS-5.7-...apk`). This is most likely the download library's sample URL. There is no evidence that it is a payload endpoint.

Found in the two store apps: `com.master.tv.market` has `http://txy.jiumaoos.com/` and the same download library; `com.overseas.store.appstore` has Tencent Bugly and Umeng crash-reporting addresses and an image server (`pic.weesunday.com`). Ordinary for an app store.

**Assessment:** remote content over plain HTTP, the ability to patch code at run time, and the silent-install permissions in the next section together form a chain that an attacker on the network could use even with no ill intent on the vendor's part. That chain was not observed being used.

## 4. Over-privileged vendor apps

From `dumpsys package`:

| Package | File | Notable permissions |
|---|---|---|
| `com.define.shellservice` | `ShellService.apk` (1.4 MB) | `INSTALL_PACKAGES`, `DELETE_PACKAGES`, `BIND_ACCESSIBILITY_SERVICE`, `SYSTEM_ALERT_WINDOW`, `RECEIVE_BOOT_COMPLETED`, `INTERNET`; requests `WRITE_SECURE_SETTINGS` |
| `com.fb` | `JMFactory.apk` (10.8 MB) | Same set, `WRITE_SECURE_SETTINGS` granted |
| `com.jm.jmlauncher` | `JmLauncher.apk` (25 KB) | Same set |
| `com.master.accessibility` | `NetflixMouse.apk` (1.4 MB) | Same set; an accessibility service named `RemoteMouseService`; it was running |
| `com.master.apps` | `AllApp.apk` (4 MB) | Only `RECEIVE_BOOT_COMPLETED`, `SYSTEM_ALERT_WINDOW` |

The file names point to more mundane purposes: `JMFactory` is probably a factory test tool, `NetflixMouse` a helper that gives the remote a mouse pointer, `AllApp` the app list. That helps explain the breadth of the permissions. It does not make them necessary.

Plain-text scan of the code files (on the device, `unzip -p | strings`):

- `NetflixMouse.apk`: the string `pm install -r `. What it installs, and from where, is unknown.
- `JMFactory.apk`: `persist.sys.jmservice.enable`.
- `ShellService.apk`, `AllApp.apk`, `JmLauncher.apk`: no plain-text address or command found. That does not mean they do not use the network (addresses may be built at run time or obfuscated).

The enabled accessibility services setting (`enabled_accessibility_services`) was `null`.

## 5. Modified home-screen mechanism

Details: [Guide §6](guide.en.md#6-home-screen-and-homejm). In short, the system looks for the home screen using `android.intent.category.HOME.JM`, and on the stock system only `com.jm.jmlauncher` carries it. The result: no other home screen can be chosen by standard means (settings, `set-home-activity`), and if the vendor's trampoline is disabled the device cannot reach a home screen. Whether this is a deliberate lock or careless customization is unknown. The effect is the same.

## 6. A package that re-enabled itself

`com.overseas.store.appstore` was disabled with `pm disable-user` (`new state: disabled-user`). About 25 minutes and one reboot later it was missing from `pm list packages -d`. During that time the packages in §4 were enabled. After they were disabled too, the disabled-package count stayed constant across several reboots. Which component re-enabled it was not determined.

## 7. Vendor system properties

```
[persist.sys.jm.url]: [https://apk.v8ying.com]
[persist.sys.jm.active.count]: [2]
[persist.sys.jm.active.date]: [<day>]
[persist.sys.wtv.brand]: [Jiumao]
[ro.jm.board.name]: [X10T]
[ro.jm.customer.name]: [YKJ]
[ro.jm.model.name]: [C201]
```

The name `apk.v8ying.com` suggests an APK server. Its root URL returned an error, it does not appear as plain text in any of the nine packages examined, and no public record of it was found. Which component reads this property is unknown.

## 8. File fingerprints (SHA-256)

Taken on the device with `sha256sum`. The files are not in this repository.

| Package | SHA-256 |
|---|---|
| `com.define.shellservice` | `238f7ec92ff528cff77cd6e9ccc859a18b7c9ba792405cc0fea64334871e9a43` |
| `com.fb` | `bfa1871242dcc3af9632f999d020e92cac24c801e794a0087cb6bf063bb23e37` |
| `com.jm.jmlauncher` | `9bd4b06586da9ed27ffbdde972841a682fe3ec8fb7600a39522e1393ba0e7ef2` |
| `com.master.accessibility` | `45cf1cb78d5885875a28270ae799b9da9801c53d8564742347de089e8e648bbf` |
| `com.master.apps` | `caa8c9d50b4ce14bde03810fa77099d4d0f05d53ed17d71222f9af03ac39b065` |
| `com.jiumao.screen.systemadplayer` | `2320ce2251f08578035036cb5558df484283e7e0e2455cfbfaf4696357164073` |
| `com.master.tv.market` | `9e91311a25d2be08f41897c3a13f9efaec53d5d98bea610a1037fec2e5d4540f` |
| `com.htc.htclauncherhighenglishd08` | `a54f5ff5ee85e8218b08b55f6605da644548285c9269d74c804ef8292f1e7016` |
| `com.overseas.store.appstore` | `94822e02b71361438ae768ccbfbe0b5f09b434fb50419b9b48a56475bf434327` |

These values were not looked up in public scanning services.

## 9. Limits of the method

- One device. Other units sold under the same model name may carry different software.
- A string scan finds only plain text. It misses obfuscated or run-time-built addresses.
- The network observation lasted 5 minutes, with the device idle and the suspect packages already disabled. It does not catch infrequent connections and does not show the "before" state.
- Nothing was decompiled. That is needed to say what `ShellService`, `NetflixMouse` and `JMFactory` really do.

## Next steps

1. Open the packages with `jadx` on a separate machine and read the install flow in `ShellService` and `NetflixMouse`.
2. Capture traffic with the suspect packages enabled and the device on an isolated network.
3. Look the fingerprints up in public scanning services.

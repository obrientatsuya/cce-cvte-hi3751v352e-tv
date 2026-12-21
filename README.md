# CCE SMART_TV (CVTE / HiSilicon Hi3751V352E) debloat, rework & notes

Everything I did to turn a slow, ad-ridden **CCE SMART_TV** (CVTE board, HiSilicon Hi3751V352E, Android 12, 1 GB RAM / 8 GB flash) into a fast, clean TV. Written up so other owners of the same (or a similar CVTE) board can do the same.

> **TL;DR:** hidden CVTE factory menu enables network ADB (root, no auth) → debloat 39 packages → replace the CVTE launcher with **Aerial** (must handle CVTE's `COMMON_HOME` intent, or the TV won't boot) → performance tweaks + two small `/vendor` init services (daily cache trim, auto-kill previous app with Spotify-while-playing exception) → deep storage clean-up → official YouTube is blocked on this uncertified device, so use **SmartTube** (renamed/iconed as "YouTube" inside Aerial).

Tested on one retail unit in Brazil, firmware build `20240305_115331`, in December 2026. **Not affiliated with CCE, CVTE, HiSilicon, Google, YouTube or any app mentioned here. Use at your own risk**, you are modifying system partitions; read the whole guide before starting, especially the warnings in [Read this first](#read-this-first).

## Table of contents

1. [About this TV (the exact model you need to match)](#about-this-tv-the-exact-model-you-need-to-match)
2. [Read this first](#read-this-first)
3. [1. Enable network ADB via the hidden CVTE factory menu](#1-enable-network-adb-via-the-hidden-cvte-factory-menu)
4. [2. Snapshot & backup](#2-snapshot--backup)
5. [3. Debloat](#3-debloat)
6. [4. Replace LauncherSpace4 with Aerial](#4-replace-launchersps4-with-aerial)
7. [5. Performance tweaks](#5-performance-tweaks)
8. [6. Init services (housekeeping + auto-kill)](#6-init-services-housekeeping--auto-kill)
9. [7. Storage deep clean](#7-storage-deep-clean)
10. [8. YouTube, SmartTube, Spotify and the other apps](#8-youtube-smarttube-spotify-and-the-other-apps)
11. [9. Security: network ADB has no authentication](#9-security-network-adb-has-no-authentication)
12. [Rollback / undo](#rollback--undo)
13. [Results (before → after)](#results-before--after)
14. [Repository layout](#repository-layout)
15. [Credits / projects referenced](#credits--projects-referenced)

## About this TV (the exact model you need to match)

Sold in Brazil as **CCE**, but underneath it is a **CVTE** board with a **HiSilicon** TV SoC. Android reports `HiDPT` / `Hisilicon` / model `SMART_TV`.

| Item | Value |
|---|---|
| Retail brand | **CCE** (Brazil) |
| Model (Android) | `SMART_TV` |
| Manufacturer / brand props | `ro.product.manufacturer=Hisilicon`, `ro.product.brand=HiDPT` |
| Product / device | `Hi3751V352E_DMO` / `Hi3751V350` |
| Build display id | `Hi3751V352E_DMO` |
| **Board (from `ro.cvte.boardname`)** | **`TP.HV352T.PB753C / TP.HV352T.PB753D / TP.HV352T.PB753E`** (CVTE board) |
| Hardware platform | `ro.hardware=bigfish`, `ro.boot.hardware=bigfish` |
| CVTE model string | `ro.cvte.model=MD_MINGCAI_OVERSEA_HI3751V350_12_512X2MB_STARKOS` |
| Customer / project | `ro.cvte.customer=MINGCAI_352_AN12` (`ro.cvte.deviceversion=DV2`) |
| **SoC** | **HiSilicon Hi3751V352E** (Hi3751V350 family), 32-bit ARMv7 (`armeabi-v7a,armeabi` only), GPU Mali-450 |
| **OS** | **Android 12** (API level 31) |
| Build / firmware | CVTE build `20240305_115331` (2024-03-05, `Tue Mar 5 11:55:13 CST 2024`); `ro.cvte.ota.version=20240305_115331`; upgrade image name `allupgrade_an12_V3520N0E_8G_512X2MB_75.bin` |
| Build type | `userdebug`, `dev-keys`, `ro.debuggable=1`, **SELinux permissive** (`androidboot.selinux=permissive`), `ro.secure=1`, `ro.adb.secure` empty |
| **Spoofed fingerprint (important!)** | `MediaTek/m7332_eu/m7332_eu:12/PPR2.180905.006.A1/builder06101951:userdebug/dev-keys`: **the fingerprint claims MediaTek m7332_eu, but the hardware is HiSilicon/CVTE.** It is a spoof and breaks device-specific checks in some apps/stores. |
| **RAM** | **1 GB** (`MemTotal` ≈ 986,988 kB, `ro.cvte.ddr=1GB`, "512X2MB") |
| **Storage** | **8 GB** flash (`ro.cvte.flash=8G`), `/data` ≈ 3.9 GB |
| Panel | `ro.cvte.panelname=TCON_QV400WHB_N10_1366_768` (1366×768 panel); UI runs at 1280×720 / 160 dpi (`wm size`, `wm density`) |
| Tuner | Silicon Tuner MaxLinear MXL661 (NTSC), `ro.cvte.tunertype=SILICON_TUNER_MAXLINEAR_MXL661_NTSC` |
| Wi-Fi | **AIC8800 USB** (`aic8800_fdrv` driver, `AICWFDBG` logs) |
| Bluetooth | none / `ro.cvte.bt.version=null`, `ro.cvte.rtkbt.enable=0` |
| DRM | Widevine HAL 1.3 (`android.hardware.drm@1.3-service.widevine`), ClearKey; `drm.service.enabled=true` |
| Stock launcher | **CVTE LauncherSpace4** `com.cvte.tv.launcher.space` (factory v5.0.39.0 in `/vendor/app/LauncherSpace4` + updated v6.0.5.0 in `/data/app`) + skin `Launcher-skin-147` (`com.cvte.tv.launcher.space.skin`) |
| Stock settings | CVTE custom `com.cvte.settings` / `com.cvte.tv.setting`: **no Developer options, no "About → Build"**, ADB only via hidden factory menu |
| Home-key quirk | `ro.CVT_EN_COMMON_HOME_INTENT=1` (Home key & boot send `MAIN + HOME + COMMON_HOME`), `ro.CVT_EN_HOME_KEY_ENTER_TV=1` |
| Factory menu | `com.cvte.fac.menu` (CVTE service menu, e.g. `MENU` + `6686`) |
| Play Store at stock | `com.android.vending` 33.9.15, GMS present, device **not** YouTube-certified |
| OCS number | `240225680` |
| ADB | TCP 5555, **no authorization prompt** (`ro.adb.secure` empty), `adb root` works directly |

The full stock property dump is in [`docs/device-props.txt`](docs/device-props.txt).

## Read this first

- **This is a `userdebug` firmware with SELinux permissive.** `adb root` works and network ADB is **root without password**, see [Security](#9-security-network-adb-has-no-authentication). Turn ADB off when you are done (the guide explains how).
- **Never touch anything in the CVTE factory menu except `DEBUG → ADB ENABLE`.** `SHIPPING INIT`, `PANEL SETTING`, `AGING MODE`, `SW UPGRADE`, etc. can change panel/colour settings, wipe the TV or leave it in test modes. While exploring I accidentally ended up with **Aging Mode** on (a factory burn-in screen-cycling test, `persist.sys.AgingMode=1`), that one is recoverable via ADB with `setprop persist.sys.AgingMode 0` (and/or factory menu `AGING MODE → OFF`), but other entries may not be.
- **On CVTE boards, do not disable/remove the stock launcher** unless the replacement home answers **both** `HOME` and `COMMON_HOME` and is **direct-boot aware**, otherwise the TV hangs at boot with no Wi-Fi/ADB (see [section 4](#4-replace-launchersps4-with-aerial)). I verified Aerial first with the stock launcher still installed, then removed it.
- **`pm uninstall -k --user 0` is reversible** (`cmd package install-existing <pkg>`), but it keeps data and, for packages installed from the store, can leave **ghost records** that make the Play Store silently fail to reinstall. See the YouTube case in [section 8](#8-youtube-smarttube-spotify-and-the-other-apps).
- Everything here was tested on the firmware above. Other CVTE boards (different `ro.cvte.boardname`) may differ: **disable/uninstall in small batches, reboot between risky steps, keep backups**.
- **Never remove** the Android core or the CVTE TV core listed in [section 3](#3-debloat), you lose HDMI/TV/remote/settings.

## 1. Enable network ADB via the hidden CVTE factory menu

There is no Developer options screen on this firmware. ADB lives in the factory menu:

1. With the TV on (main screen or any source), press **`MENU`** on the remote and type **`6 6 8 6`** quickly.
, Other known CVTE codes if that does nothing: `MENU` + `1 1 4 7`; `Source/Input` + `2 5 8 0`; `Picture → Contrast` + `9 7 3 5` (short menu, sometimes without ADB).
2. A blue/grey English menu opens (**Factory Menu**, `com.cvte.fac.menu`). Go to **`DEBUG`** → **`ADB ENABLE`** → **`ON`**.
3. Exit with `EXIT`/`BACK` (twice). On some units the ADB setting only takes effect after a power cycle (unplug 10 s).
4. From a PC on the same network:

```bash
adb connect 192.168.0.166:5555
adb devices           # 192.168.0.166:5555  device  product:Hi3751V352E_DMO model:SMART_TV device:Hi3751V350
adb root              # restarts adbd as root, no prompt on this board
adb shell id          # uid=0(root)
```

Notes:
- No "Allow USB debugging?" dialog appears: `ro.adb.secure` is empty. `adb root` works out of the box (`ro.debuggable=1`).
- **Aging Mode fix** (if you accidentally enable it): `adb shell setprop persist.sys.AgingMode 0` (and `getprop sys.factorymenu` should return to 0 after leaving the factory menu with `input keyevent 4`). The Aging View is a window from `com.cvte.tv.api.impl` ("Aging View", `persist.sys.AgingMode=1`), and `sys.factorymenu=1` while the factory menu is open. Screenshot/UI dump help confirm it.
- The TV IP is whatever your router gives it (this unit was `192.168.0.166`). Find it in the router; a quick `ping` sweep + TCP scan for port 5555 also finds it.
- **Turn ADB off when done:** factory menu → `DEBUG` → `ADB ENABLE` → `OFF`.

## 2. Snapshot & backup

```bash
adb shell pm list packages -f                > pkg-all-f.txt     # package -> APK path
adb shell pm list packages                   > packages-before.txt
adb shell getprop                            > device-props.txt
adb shell settings list global               > settings-global.txt
adb shell settings list secure               > settings-secure.txt
adb shell dumpsys package com.cvte.tv.launcher.space > launcher-dumpsys.txt
```

For the stock launcher, back up **both** the factory APK in `/vendor/app` and the updated one in `/data/app` before removing it:

```bash
adb pull /vendor/app/LauncherSpace4/LauncherSpace4.apk                          # factory v5.0.39.0
adb pull /vendor/app/Launcher-skin-147/Launcher-skin-147.apk                    # skin
adb pull "/data/app/~~…==/com.cvte.tv.launcher.space-…==/base.apk"               # updated v6.0.5.0 (path from pm path / dumpsys)
```

The APKs are **not** redistributed in this repo (CVTE copyright), back them up from your own TV. The lists in [`lists/`](lists/) and props in [`docs/`](docs/) are included.

## 3. Debloat

109 packages → 71 after debloat (the repo's final snapshot has 74 with SmartTube, VLC and Spotify added later by the owner). Use **`pm uninstall -k --user 0 <pkg>`** (keeps data, restorable with `cmd package install-existing <pkg>`); one package per command, small batches, check the TV between batches. The exact 39 packages removed are in [`lists/removed-packages.txt`](lists/removed-packages.txt) and [`docs/debloat-log.txt`](docs/debloat-log.txt).

### Removed

**Screen sharing / casting / phone remote (the slow "Share" stuff)**
- `com.cvte.dssshare.dlna`: DLNA share daemon
- `com.maxhub.screenshare.server.tv`: MaxHub/MAXHUB screen-share server (ran in background, ~44 MB)
- `com.screenshare.platform`: "ShareServer" casting service (~31 MB)
- `com.hisilicon.miracast`: Miracast receiver
- `com.stark.bytelloremoteserver`: phone remote/share WebSocket server (port 8125, ~23 MB)
- `com.google.android.apps.mediashell`: Chromecast built-in receiver
- `com.flare.hubtv`: ad-supported HubTV/Seraphic content app

**Ads, telemetry, OEM content/portals**
- `com.cvte.industries`: push messenger + `AdReceiver`
- `com.cvte.tv.pictorial`: ad screensaver (also later removes the stale `screensaver_components` reference to `com.cvte.tv.pictorial/...ScreenSaverService`)
- `com.cvte.tv.weather`: stock weather widget
- `com.cvte.tv.steward`: "cleaner" with scheduled optimisation (`WelcomeActivity`, `AppPermissionActivity`)
- `com.seraphic.openinet.cvte`: ad portal/browser
- `com.stark.store`: CVTE/Stark app store (the source of the CVTE-signed "YouTube" update)
- `com.cvte.tv.ucservice`: unknown boot service (`TvAuthService`, `TvUcBlockService`, ~24 MB; safe to disable per XDA reports)

**OEM media / tools / updater**
- `com.hisilicon.higallery`: gallery/file browser (USB file manager)
- `com.cvte.tv.media`: built-in USB media player
- `com.cvte.tv.systemupgrade`: OTA updater
- `com.cvte.factory.at`, `com.cvte.license.at`, `com.cvte.tv.tools`: dormant factory tools (`TModeService`, `TvLabAgingService`, …)
- `com.cvte.tv.launcher.space` + `com.cvte.tv.launcher.space.skin`: stock launcher (see [section 4](#4-replace-launchersps4-with-aerial); done after the replacement was verified)

**Preloaded third-party (your choice, reinstall from Play Store if you want them)**
- `com.spotify.tv.android` (was reinstalled later by the owner), `com.google.android.youtube.tv` (see [section 8](#8-youtube-smarttube-spotify-and-the-other-apps)), `org.videolan.vlc` (reinstalled later by the owner), `com.amazon.amazonvideo.livingroom` (Prime Video)

**Google extras**
- `com.google.android.feedback`, `com.google.android.gms.location.history`, `com.google.android.onetimeinitializer`, `com.google.android.partnersetup`, `com.google.android.apps.restore` (gms-core-backup-store)

**AOSP dead weight for a TV**
- `com.android.traceur` (system tracing), `com.android.cellbroadcastreceiver`, `com.android.cellbroadcastservice`, `com.android.cameraextensions`, `com.android.companiondevicemanager`, `com.android.bluetoothmidiservice`, `com.android.dynsystem`, `com.android.onetimeinitializer`

### Kept (do **not** remove)

- **Store & apps:** `com.android.vending` (Play Store), `com.google.android.gms`, `com.google.android.gsf`, `com.netflix.mediaclient`, `org.jellyfin.androidtv`, `com.stremio.one`, plus the installed launcher `app.orchard.tv` (Aerial).
- **CVTE TV core (HDMI / TV / remote / inputs / settings):**
, `com.cvte.tv.api.impl`: TV input player, hotkeys, Aging/Factory API (`TVApi`)
, `com.cvte.tv.setting`: live-TV UI (`TvSettingActivity`), channel/number keys, info banner
, `com.cvte.tv.globalui`: Source/Input menu (`InputSourceActivity`)
, `com.cvte.tvservice`: vendor TV service (`TvService`, `TvJobService`)
, `com.cvte.settings`: CVTE Settings app
, `com.cvte.fac.menu`: the factory menu itself (needed to toggle ADB back off)
, `com.cvte.factory.service`: `KeyService` / factory key handling
, `com.cvte.tv.provision`: provisioning (dormant; kept for safety)
, `com.hisilicon.rmservice`: HiSilicon resource/remote manager (the remote's accessibility service lives here)
, `com.vendor.vnaudiomanager`: audio routing
- **Android core:** `com.android.systemui`, `com.android.inputmethod.latin`, `com.android.webview`, all `com.android.providers.*`, `com.android.packageinstaller`, `com.android.permissioncontroller`, `*.ext.services`/`*.ext.shared`, `com.android.modulemetadata`, connectivity/network stack, etc., see [`lists/kept-core-packages.txt`](lists/kept-core-packages.txt).

`pm disable-user` is reported not to stick on some CVTE firmwares (the firmware re-enables packages at boot); `pm uninstall -k --user 0` does stick. After uninstalling, lingering persistent processes may keep running until the next reboot (e.g. `ucservice`).

## 4. Replace LauncherSpace4 with Aerial

**Why Aerial:** it is tiny (~3 MB), ad-free, open source, localized (incl. Brazilian Portuguese), and, crucially, its standard APK (v2.33) declares `HOME` + `COMMON_HOME` in the same filter and its `MainActivity` is `directBootAware`. That is exactly what CVTE's boot/home intent needs (`ro.CVT_EN_COMMON_HOME_INTENT=1` sends `MAIN + HOME + COMMON_HOME`). Other launchers without those (FLauncher, Free My TV, etc.) will not boot on this board; `Free My TV` explicitly refuses to switch on CVTE sets with that property.

**Steps that worked (do not skip the reboot test):**

```bash
adb install -r aerial-standard.apk            # Aerial 2.33 standard, from github.com/pengchujin/aerial-tv/releases
adb shell pm grant app.orchard.tv android.permission.WRITE_SECURE_SETTINGS
adb shell cmd notification allow_listener app.orchard.tv/app.orchard.tv.guard.RevivalListener
adb shell appops set app.orchard.tv SYSTEM_ALERT_WINDOW allow
adb shell cmd package set-home-activity app.orchard.tv/.MainActivity
```

`set-home-activity` sets Aerial as the preferred home for the plain `HOME` intent, **but the first combined `HOME + COMMON_HOME` intent still opens a chooser** (both launchers match). Trigger it once so the chooser can store the preference for that intent too:

```bash
adb shell am start -a android.intent.action.MAIN -c android.intent.category.HOME -c android.intent.category.COMMON_HOME
```

On the TV: select **Aerial** → **Always** ("Sempre"). Then verify both intents resolve to Aerial:

```bash
adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME
adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME -c android.intent.category.COMMON_HOME
# both must print: app.orchard.tv/.MainActivity
```

Reboot and confirm the TV boots into Aerial and ADB comes back, **with the stock launcher still installed as fallback**. Only then remove it:

```bash
adb shell pm uninstall com.cvte.tv.launcher.space          # removes the /data/app update (≈62 MB) and drops the user-0 install; /vendor factory APK stays as restore source
adb shell pm uninstall com.cvte.tv.launcher.space.skin
```

If you later need it back: `adb shell cmd package install-existing com.cvte.tv.launcher.space` (and re-select it as home). **Do not disable the stock launcher before Aerial has booted once as home**, a non-direct-boot-aware home leaves the TV stuck at the logo with no ADB.

Other Aerial notes:
- `cmd package compile -m speed -f app.orchard.tv` makes Aerial noticeably smoother on this 1 GHz SoC (takes ~20 s).
- Aerial's own **Home Guard** (accessibility service `app.orchard.tv/.guard.HomeGuardService`) enables itself on install/first run; with the stock launcher removed it is not strictly needed, but it is harmless and was kept.
- The **Home key inside Aerial** goes to live TV (`com.cvte.tv.setting/.TvSettingActivity`) thanks to `ro.CVT_EN_HOME_KEY_ENTER_TV=1`. Use the remote's Back/Home behaviour as you prefer; Aerial's grid has tiles for apps and inputs ("Definição da TV", "Definições", etc.).

### Aerial phone-page API (port 8790)

Aerial runs a local NanoHTTPD page for the phone: `http://<tv-ip>:8790/<token>/`. The 8-char token lives in `/data/data/app.orchard.tv/shared_prefs/phone_page.xml`. Useful endpoints (all under the token prefix; `curl` examples):

```bash
adb shell "cat /data/data/app.orchard.tv/shared_prefs/phone_page.xml"
# <string name="token">abcdefgh</string>   ->   TOKEN=abcdefgh
BASE="http://192.168.0.166:8790/abcdefgh"

curl "$BASE/api/state"                                                   # JSON: wallpapers, selected, screensaver, apps (names/icons), settings
curl -F "photo=@wallpaper.jpg;type=image/jpeg" "$BASE/api/upload"       # upload photo -> becomes a "My Photo" wallpaper (auto-selected)
curl -d "id=photo:xxxx" "$BASE/api/wallpaper"                            # select wallpaper
curl -d "mode=photos" "$BASE/api/screensaver"                            # screensaver: aerial|photos|clock|videos|system|sleep
curl -d "app=org.smarttube.stable" -d "name=YouTube" "$BASE/api/app/name"   # rename an app tile (blank resets)
curl -F "picture=@tile.png;type=image/png" "$BASE/api/icon?app=org.smarttube.stable"   # custom tile art, cropped to 16:9 1280x720 PNG, stored in files/icons/<pkg>.png
curl -d "app=org.smarttube.stable" "$BASE/api/icon/reset"               # back to the app's own art
```

**Wallpaper + screensaver** on this unit: photo uploaded through `/api/upload` (selected as `photo:<id>`), screensaver mode `photos` (only that photo in `My Photos`), and the Android dream component pointed at Aerial's dream service:

```bash
adb shell settings put secure screensaver_components app.orchard.tv/app.orchard.tv.dream.AerialDream
adb shell settings put secure screensaver_enabled 1
```

Also add `<boolean name="own_screensaver" value="true" />` inside `<map>` of `/data/data/app.orchard.tv/shared_prefs/system.xml` (app stopped while editing; owner `10061:10061`, mode 660) so Aerial considers it owns the system screensaver and keeps it. *(Editing SharedPreferences XML with `sed` from PowerShell is a good way to corrupt it, write the file locally as LF and push it.)*

**Rename SmartTube to "YouTube" with the YouTube logo** (what the owner asked for): `/api/app/name` sets `YouTube` (stored in `settings.xml` `app_names`), `/api/icon` uploads a 1280×720 tile (white background + official logo). Aerial stores it as `files/icons/org.smarttube.stable.png`. The phone-page's icon library (`IconLibrary`) also has built-in app pictures via `/api/icon/pick`. This rename only affects **Aerial**; the Android package stays `org.smarttube.stable`.

## 5. Performance tweaks

```bash
adb shell settings put global window_animation_scale 0.0
adb shell settings put global transition_animation_scale 0.0
adb shell settings put global animator_duration_scale 0.0

# ART compile the apps you actually open (took: Aerial 18 s, Jellyfin 38 s, Stremio 43 s, Play Store 109 s, Netflix 182 s)
adb shell cmd package compile -m speed -f app.orchard.tv
adb shell cmd package compile -m speed -f org.jellyfin.androidtv
adb shell cmd package compile -m speed -f com.stremio.one
adb shell cmd package compile -m speed -f com.android.vending
adb shell cmd package compile -m speed -f com.netflix.mediaclient

adb shell pm trim-caches 1099511627776        # free all app caches (never app data/logins)
adb shell setprop persist.sys.lr.dropcache_enable false   # CVTE low-RAM cache-drop toggle (HiRMS only triggers drop-cache under ~100 MB free anyway)
```

- The CPU governor is already `performance` at boot (`/sys/devices/system/cpu/cpufreq/policy0`), there is nothing to gain there.
- `ro.CVT_EN_MEMOPT=1`, `ro.CVT_EN_TRIM_MEM_ON_YTB_AND_TV=1` are read-only vendor flags (cannot be changed without rebuilding vendor).
- **Wi-Fi power-save loop, investigated and deliberately removed.** I first added an init loop forcing `iw dev wlan0 set power_save off`. Measurements showed the Android/CVTE framework itself re-enables power save about every 20-30 s (and around idle/screensaver events), so the loop just fought it: logs showed `wlan0 power_save ON -> OFF` every 20-40 s. Toggling the `power_save` flag is only a firmware setting (it does not power-cycle the AIC8800 USB radio and does not damage or overheat anything), but the fight is pointless, with the loop stopped, power save stays at the vendor default (`on`) and nothing oscillates. If streaming later feels jittery, look elsewhere first.
- The `HiRMS_RamController` (`com.hisilicon.rmservice`) drops caches when available RAM is below ~100 MB; after debloat the TV idles with 380-460 MB available, so it no longer fires.

## 6. Init services (housekeeping + auto-kill)

Both are plain shell scripts started by Android `init` from `/vendor`: they survive reboots and are not app-level hacks. Files are in [`scripts/`](scripts/); [`scripts/install-vendor-scripts.sh`](scripts/install-vendor-scripts.sh) pushes them.

### Gotchas discovered on this firmware

- `/vendor` is `/dev/block/mmcblk0p22` ext4 (read-only at boot). `adb root` + **`adb remount`** remounts it `rw` (remount succeeded; writes persist in the real partition). New `.rc` files in `/vendor/etc/init/` are parsed at the **next boot**.
- **Even with SELinux permissive**: `init` refuses to start a service whose executable has no domain transition: `ComputeContextFromExecutable()` compares the computed context with `init`'s own context and fails with *"File /system/bin/sh (labeled ...shell_exec...) has incorrect label or no domain transition from u:r:init:s0..."*, the check is kept in permissive mode on purpose. Adding **`seclabel u:r:su:s0`** to the service made it start (the adbd-root domain exists and permissive lets it run).
- Service options (`class`, `user`, `group`, `seclabel`) must be indented in the `.rc`; rc files need LF line endings; script shebang must be LF.
- Scripts can be tested with `/system/bin/sh -n <script>` first. Service state: `getprop init.svc.<name>`. Restart after editing a script: `setprop ctl.stop <name>; setprop ctl.start <name>` (init re-reads the script on start), changing the `.rc` itself needs a reboot.

`seclabel u:r:su:s0` is what runs both services as root shell in the `su` domain (the same context `adb root` uses).

### 6.1 `cvte_housekeeping`: automatic cache trim (data/logins never touched)

`/vendor/etc/init/cvte_housekeeping.rc` → `/vendor/bin/cvte_housekeeping.sh`
- after the boot completes, waits 30 min, runs `pm trim-caches 1099511627776`, logs `Housekeeping` in logcat, then loops roughly every ~24 h.
- Only `cache/` directories are cleared. Logins, accounts, app databases, the Aerial photo/backdrop, downloaded media and saves are app **data**, never touched. (`pm trim-caches` is the same mechanism Android uses when storage gets low; Android also auto-trims caches on low storage by itself.)

### 6.2 `cvte_autokill`: close the previous app when you switch apps

`/vendor/etc/init/cvte_autokill.rc` → `/vendor/bin/cvte_autokill.sh`
- Watches the **event log** (no busy polling): `logcat -b events -v brief -s wm_set_resumed_activity -T 1` gives one line per resumed activity, e.g. `[0,org.smarttube.stable/com.liskovsoft...BrowseActivity,reason]`.
- On each new resumed package (after ignoring helper packages), it `cmd activity force-stop`s the previous user app (native `cmd`, faster than the `am` script). Logs to logcat tag `AutoKill`.
- **Ignored (never tracked/killed):** `app.orchard.tv` (Aerial home & AerialDream screensaver, treated as home), and all `com.android.*` (except `com.android.vending`), `com.google.*`, `com.cvte.*`, `com.hisilicon.*`, `com.vendor.*`, `android`: these are system/Google/CVTE helper activities (permission dialogs, settings, sign-in sheets, TV input, etc.). If an app opens a helper dialog and you then go Home, the app is killed when the dialog finishes/Home resumes.
- **User apps are killed when you leave them**: going to Home, the screensaver/AerialDream, another app, or the Play Store. `com.android.vending` (Play Store) is treated as a user app too: leaving it kills all its processes (~100 MB), **caveat: leaving Play Store while a download/install is in progress cancels it**.
- **Music apps (Spotify) are protected only while actually playing.** `MUSIC_PKGS = com.spotify.tv.android com.spotify.music com.spotify.lite com.spotify.kids`.
, Before force-stopping a music package, `is_playing <pkg>` checks (1) `dumpsys media_session` for `package=<pkg>` with `state=PlaybackState {state=3(playing)` or `state=6(buffering)`, or (2) `dumpsys audio` for an `AudioPlaybackConfiguration` line with `state:started` belonging to a PID of that package.
, Playing → left alone and keeps playing on Home/another app/the screensaver (the AerialDream screensaver does not touch audio). Logs `mantendo musica tocando: <pkg>`.
, Paused → killed like any app (`app anterior fechado: <pkg>`).
, `sweep_music` closes other music packages that are still alive in background but no longer playing (`musica pausada fechada: <pkg>`); it never touches the package that just resumed.
- Trade-off: reopening a killed app is a cold start (1-2 s slower), in exchange for not leaving 150 MB+ processes cached (SmartTube alone used ~157 MB RSS, VLC ~78 MB).
- Adjust the lists at the top of the script if you want to exempt other apps (e.g. a music player, or `com.android.vending` to let Play Store keep downloading in background, treat `com.android.vending` as helper by removing its `helper=0` case).

## 7. Storage deep clean

After debloat the `/data` partition (3.9 GB) was still at ~1.3-1.4 GB used. Deep audit + clean-up brought it to **875 MB used / 3.1 GB free** (later ~1.0 GB / 2.9 GB after installing SmartTube, VLC and Spotify).

What was found and removed (~450 MB):

| Item | Size | Notes |
|---|---|---|
| `/data/user_de/0/com.android.packageinstaller/no_backup/package*.apk` | **98 MB** | stale orphaned APK from an install session dated months earlier (`install_results.xml` empty). Delete the APK file. |
| Leftover data of apps uninstalled with `-k --user 0` | **~195 MB** | Spotify 165 MB, Amazon 20 MB, Flare/HubTV 5.4 MB, dssshare 2.8 MB, … under `/data/user/0/<pkg>`, `/data/user_de/0/<pkg>`, `/data/media/0/Android/data/<pkg>`. Delete only dirs of packages that are not installed (`pm list packages`). |
| Stale update APKs of already-uninstalled packages in `/data/app` | **~92 MB** | `com.cvte.tv.pictorial` (60 MB) and `com.seraphic.openinet.cvte` (32 MB). `pm uninstall <pkg>` (all users) removes the `/data/app/~~hash==/…` directory and leaves only the factory APK uninstalled for user 0. |
| `/data/tombstones/*` | **25 MB** | crash dumps from May-Jul 2026 |
| Play Store download leftovers (`/data/user/0/com.android.vending/files/phonesky-download-service`) | **~33 MB** | transient; Play Store cleaned it itself after updates finished |
| `/data/media/0/Logs` (screenshare logs), `/data/local/tmp` leftovers | ~2.5 MB | |
| `pm trim-caches 1099511627776` | ~500 MB (earlier pass) | only caches |

What legitimately remains in `/data/app` (~693 MB): Netflix 254 MB, Stremio 239 MB, GMS 134 MB, Jellyfin 45 MB, Aerial 20 MB, includes the `speed`-compiled odex/oat; not worth touching. Other: `dalvik-cache` 96 MB (boot classpath, never delete), app data ~50 MB (GMS 38 MB, most of the rest), `user_de` 4 MB, sdcard 3 MB.

Warning: an app you installed from Play Store can be reinstalled silently if Play Store had a pending update (and if you delete it wrong it leaves a ghost record, next section).

## 8. YouTube, SmartTube, Spotify and the other apps

- **Play Store "Install" on YouTube did nothing (button returned to "Download")**: the preinstalled `com.google.android.youtube.tv` (v9.0.56, `installerPackageName=com.stark.store`: pushed by CVTE's Stark Store) was removed with `pm uninstall -k --user 0`; its `/data/app` code was later gone, but a stale package record (with its own signature `a6d4d8c`) remained. Play Store tried to update an inconsistent package and failed silently. **Fix:** `adb shell pm uninstall com.google.android.youtube.tv` removed the record; Play Store then installed YouTube for Android TV 8.02.303 in ~16 s.
- **But the official YouTube app then says "YouTube isn't compatible with this device".** Since 2025 Google blocks YouTube on **uncertified AOSP devices** (server-side). This CVTE/HiSilicon board with a spoofed MediaTek fingerprint is not certified, nothing to fix by reinstalling. So I removed the official app again.
- **SmartTube** is the working replacement: official GitHub release `32.99s`, build **`armeabi-v7a`** (24.5 MB, `org.smarttube.stable`, ad-free, SponsorBlock, supports 32-bit). `adb install -r SmartTube_stable_32.99_armeabi-v7a.apk`. It works on this TV. Inside Aerial it was renamed to "YouTube" with a custom tile (see [section 4](#4-replace-launchersps4-with-aerial)).
- **Netflix** was left alone in this project (installed 9.47.0; not tested/fixed here).
- **Jellyfin** 0.20.2 and **Stremio** 1.14.1 work as installed; **VLC** 3.7.2 and **Spotify TV** 9.2.10.3040 were reinstalled by the owner from Play Store after the debloat (they are not part of the debloated core list).
- Play Store is old (33.9.15) but works; GMS auto-updated to 26.48.32.

### Playing videos from a USB drive (VLC storage permission)

The stock CVTE USB file browser and media player (`com.hisilicon.higallery`, `com.cvte.tv.media`) were removed in the debloat, so VLC is the player for pen drives. On Android 12, VLC installed from Play Store starts with **no storage permission**: it lists the USB drive's folders (mounted at `/storage/sda1`, vfat, check with `sm list-volumes all`) but every folder shows *"No media files found"*. Grant "all files access" and the legacy storage permissions:

```bash
adb shell appops set org.videolan.vlc MANAGE_EXTERNAL_STORAGE allow
adb shell pm grant org.videolan.vlc android.permission.READ_EXTERNAL_STORAGE
adb shell pm grant org.videolan.vlc android.permission.WRITE_EXTERNAL_STORAGE
adb shell cmd activity force-stop org.videolan.vlc   # reopen VLC afterwards
```

The next time VLC opens it detects the USB volume and asks to add it to its media library (answer yes). Playback can be checked directly without the remote:

```bash
adb shell am start -a android.intent.action.VIEW -t video/x-msvideo -p org.videolan.vlc \
  -d "file:///storage/sda1/FOLDER/EPISODE.avi"     # URL-encode spaces and accents in the path
```

In VLC use the **Browse** ("Navegação") tab: `sda1 → folder → episode`. The library "Video" tab can stay at 0 videos until its scan finishes; folder browsing works immediately. Tested with AVI episodes (`video/x-msvideo`) playing through MediaCodec on the Hi3751V352E.

---

## 9. Security: network ADB has no authentication

With `ADB ENABLE = ON`, `adbd` listens on `0.0.0.0:5555` with **no authorization** and `adb root` succeeds directly. It is not reachable from the internet (only your LAN), but **any device on the same Wi-Fi/LAN** (guests, IoT, a compromised PC/phone) can take root on the TV. Turn it **OFF** when you are done:

> Remote: `MENU` + `6686` → `DEBUG` → `ADB ENABLE` → `OFF` (and exit).

Also note the TV runs `ro.debuggable=1` / `userdebug` with SELinux permissive, that's the stock firmware, not something this guide changed.

## Rollback / undo

- Reinstall a removed package: `adb shell cmd package install-existing <pkg>`.
- Stock launcher: `adb shell cmd package install-existing com.cvte.tv.launcher.space` (and `.skin`), then `cmd package set-home-activity com.cvte.tv.launcher.space/.MainActivity` or pick it in the Home chooser. If you had removed Aerial first, restore the stock launcher before rebooting.
- Aerial rename/icon: `POST /api/icon/reset` (`app=<pkg>`) and `POST /api/app/name` with an empty `name`.
- Screensaver back to stock: it pointed at a non-existent DeskClock component, so there is no useful stock value; disable with `settings put secure screensaver_enabled 0` or set Aerial's mode to `sleep`/`system` on the phone page.
- Init services: `rm /vendor/etc/init/cvte_housekeeping.rc /vendor/bin/cvte_housekeeping.sh /vendor/etc/init/cvte_autokill.rc /vendor/bin/cvte_autokill.sh` (after `adb remount`), then reboot. To stop now: `setprop ctl.stop cvte_housekeeping` / `setprop ctl.stop cvte_autokill`.
- Performance tweaks: set the three animation scales back to `1.0`; `cmd package compile --reset <pkg>` undoes `speed` compilation; `setprop persist.sys.lr.dropcache_enable true`.
- Factory reset from the CVTE settings app / factory menu `SHIPPING INIT` restores the stock user-data state (system `/vendor` changes and removed system apps for user 0 remain until you reinstall them).

## Results (before → after)

| Metric | Stock | After rework |
|---|---|---|
| Installed packages | 109 | 71 core (debloated, includes Aerial); 74 with SmartTube, VLC and Spotify added later by the owner |
| Removed | n/a | 39 packages (see [`lists/removed-packages.txt`](lists/removed-packages.txt)) |
| Launcher memory (PSS) | LauncherSpace4 **~89 MB** (RSS ~97-114 MB) | Aerial **~45-48 MB** (RSS ~100 MB) |
| Swap (ZRAM) after boot | ~330-345 MB used | ~0.5-0.8 MB used |
| Available RAM (idle) | ~277-300 MB | ~380-460 MB |
| `/data` used of 3.9 GB | ~1.8 GB / 2.1 GB free | **875 MB used / 3.1 GB free** right after cleanup; ~1.0 GB / 2.9 GB with the extra apps |
| Wi-Fi power save | on (vendor default) | on (vendor default; fighting loop removed) |
| Ad screensaver / weather / share / Cast bloat | running in background | removed |
| YouTube | crashes / incompatible | official app blocked by Google → SmartTube (as "YouTube" tile) |
| Boot after reboot | stock launcher | Aerial (tested across multiple reboots) |

## Repository layout

```
README.md
LICENSE
scripts/cvte_housekeeping.sh     /vendor/bin/cvte_housekeeping.sh
scripts/cvte_housekeeping.rc     /vendor/etc/init/cvte_housekeeping.rc
scripts/cvte_autokill.sh         /vendor/bin/cvte_autokill.sh
scripts/cvte_autokill.rc         /vendor/etc/init/cvte_autokill.rc
scripts/install-vendor-scripts.sh  helper: adb root + remount + push the four files
lists/packages-before.txt        all 109 packages at stock
lists/removed-packages.txt       39 removed packages with reasons
lists/kept-core-packages.txt     71 packages kept after debloat (+ Aerial)
lists/packages-final.txt         snapshot with the owner's later apps (74)
lists/extra-apps.txt             SmartTube / VLC / Spotify
docs/device-props.txt            full getprop (stock)
docs/debloat-log.txt             output of the uninstall batches
```

Install the init scripts (needs ADB enabled + `adb root`):

```bash
./scripts/install-vendor-scripts.sh
adb reboot        # init reads the new .rc files at boot
adb shell getprop init.svc.cvte_housekeeping   # running
adb shell getprop init.svc.cvte_autokill       # running
```

Not included here on purpose: CVTE launcher APKs (proprietary), Aerial/SmartTube APKs (download from their releases), the YouTube logo tile and the Pinterest wallpaper used on this unit (third-party art/trademarks). Make your own tile and use Aerial's upload API.

## Credits / projects referenced

- **Aerial launcher**: [pengchujin/aerial-tv](https://github.com/pengchujin/aerial-tv) (v2.33 `aerial-standard.apk`; COMMON_HOME + direct-boot support, phone-page API). The launcher that runs here.
- **SmartTube**: [yuliskov/SmartTube](https://github.com/yuliskov/SmartTube) (release 32.99s, `armeabi-v7a` build). YouTube client that works on uncertified TVs.
- **CleanYourTV**: [Gathin23/cleanyourtv](https://github.com/Gathin23/cleanyourtv) and its [Sankey SMART_TV HiSilicon Hi3751V350 / Android 12 list](https://cleanyourtv.tools/tvs/sankey/smart-tv-hi3751v350/), main debloat reference (ads/pictorial/steward/weather/feedback list, "keep the stock launcher / no FallbackHome" warning, ADB via factory menu).
- **cvte-tv-home**: [nomino0/cvte-tv-home](https://github.com/nomino0/cvte-tv-home), CVTE `COMMON_HOME` / direct-boot / factory cache-flusher notes.
- **Free My TV**: [simbasjungles/free-my-tv](https://github.com/simbasjungles/free-my-tv), evaluated as a launcher, **not used**: it deliberately refuses CVTE boards with `ro.CVT_EN_COMMON_HOME_INTENT=1`.
- **Aerial English docs / manifest**: for the direct-boot + COMMON_HOME filters; **AOSP 12 `init` / `service.cpp` / `MediaSessionRecord`** sources, for the `seclabel` behaviour and the `media_session` dump format.
- **Wikimedia Commons**: official YouTube logo SVG/PNG (`YouTube_Logo_2017.svg`, `YouTube_full-color_icon_(2017).svg`) used only to compose a local Aerial tile; logo is a YouTube trademark.
- Community XDA notes about disabling `com.cvte.tv.ucservice` ("TvUAService" notifications) and the CVTE factory-menu codes `6686` / `1147`.
- Aerial's own phone-page (`index.html`, `PhoneServer.kt`, `AppNames.kt`, `CustomIcons.kt`, `Wallpapers.kt`), the API used for wallpaper, screensaver, rename and icon.

## License

MIT, see [LICENSE](LICENSE). Applies to the scripts, lists and documentation in this repository only. All third-party names, trademarks and apps belong to their owners.

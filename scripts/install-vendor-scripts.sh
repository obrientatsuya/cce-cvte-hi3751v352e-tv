#!/usr/bin/env bash
# Pushes the two CVTE init services (cache housekeeping + app auto-kill) to /vendor.
# Requires: adb connected on the TV network, network ADB enabled in the CVTE factory menu.
# Tested on CCE SMART_TV / CVTE TP.HV352T.PB753C-D-E / HiSilicon Hi3751V352E / Android 12.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"

adb root >/dev/null 2>&1 || true
sleep 2
adb wait-for-device
adb remount

adb push "$HERE/cvte_housekeeping.sh" /vendor/bin/cvte_housekeeping.sh
adb push "$HERE/cvte_housekeeping.rc" /vendor/etc/init/cvte_housekeeping.rc
adb push "$HERE/cvte_autokill.sh"     /vendor/bin/cvte_autokill.sh
adb push "$HERE/cvte_autokill.rc"     /vendor/etc/init/cvte_autokill.rc

adb shell 'chown root:shell /vendor/bin/cvte_housekeeping.sh /vendor/bin/cvte_autokill.sh
chmod 755 /vendor/bin/cvte_housekeeping.sh /vendor/bin/cvte_autokill.sh
chown root:root /vendor/etc/init/cvte_housekeeping.rc /vendor/etc/init/cvte_autokill.rc
chmod 644 /vendor/etc/init/cvte_housekeeping.rc /vendor/etc/init/cvte_autokill.rc
/system/bin/sh -n /vendor/bin/cvte_housekeeping.sh
/system/bin/sh -n /vendor/bin/cvte_autokill.sh
sync'

echo "Files installed. Reboot the TV (adb reboot) so init picks up the new .rc files."
echo "After reboot check: adb shell getprop init.svc.cvte_housekeeping ; adb shell getprop init.svc.cvte_autokill"

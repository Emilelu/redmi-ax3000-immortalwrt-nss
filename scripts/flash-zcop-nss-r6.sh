#!/bin/sh
set -e
UBI=/tmp/zcop_nss_r6_factory.ubi
WANT_MD5=90f95ed90aadf8137057632396a6b2c2
STATUS=/tmp/flash_zcop_nss_r6.status
LOG=/tmp/flash_zcop_nss_r6.log

if [ "$1" = "--run" ]; then
  exec >"$LOG" 2>&1
  trap 'echo "fail line $LINENO" > "$STATUS"' EXIT
  echo "running" > "$STATUS"
fi

[ -f "$UBI" ] || { echo "missing $UBI"; exit 1; }
command -v ubiformat >/dev/null 2>&1 || { echo "ubiformat missing"; exit 1; }
command -v nvram >/dev/null 2>&1 || { echo "nvram missing"; exit 1; }
command -v md5sum >/dev/null 2>&1 || { echo "md5sum missing"; exit 1; }

GOT=$(md5sum "$UBI" | awk '{print $1}')
[ "$GOT" = "$WANT_MD5" ] || { echo "md5 mismatch: $GOT"; exit 1; }

grep -q '"rootfs"' /proc/mtd || { echo "no rootfs mtd"; exit 1; }
grep -q '"rootfs_1"' /proc/mtd || { echo "no rootfs_1 mtd"; exit 1; }
[ "$(grep '"rootfs"' /proc/mtd | cut -d: -f1)" = "mtd18" ] || { echo "rootfs not mtd18"; exit 1; }
[ "$(grep '"rootfs_1"' /proc/mtd | cut -d: -f1)" = "mtd19" ] || { echo "rootfs_1 not mtd19"; exit 1; }

SLOT=$(grep -oE 'ubi.mtd=[A-Za-z0-9_-]+' /proc/cmdline | cut -d= -f2)
if [ "$SLOT" = "rootfs" ]; then
  CUR_IDX=0
  TARGET=/dev/mtd19
  TARGET_NAME=rootfs_1
  FLAG_BOOT=1
elif [ "$SLOT" = "rootfs_1" ]; then
  CUR_IDX=1
  TARGET=/dev/mtd18
  TARGET_NAME=rootfs
  FLAG_BOOT=0
else
  echo "unknown slot: $SLOT"; exit 1
fi

BOOT_FLAG=$(nvram get flag_boot_rootfs)
LAST_FLAG=$(nvram get flag_last_success)
[ "$BOOT_FLAG" = "$CUR_IDX" ] || { echo "flag_boot_rootfs=$BOOT_FLAG not current slot $CUR_IDX"; exit 1; }
[ "$LAST_FLAG" = "$CUR_IDX" ] || { echo "flag_last_success=$LAST_FLAG not current slot $CUR_IDX"; exit 1; }

echo "current slot: $SLOT (idx $CUR_IDX) -> target: $TARGET ($TARGET_NAME, idx $FLAG_BOOT)"
echo "md5 OK: $GOT"
echo "current flags: boot_rootfs=$BOOT_FLAG last_success=$LAST_FLAG try1=$(nvram get flag_try_sys1_failed) try2=$(nvram get flag_try_sys2_failed) ota_reboot=$(nvram get flag_ota_reboot) boot_success=$(nvram get flag_boot_success)"

if [ "$1" != "--run" ]; then
  echo "CHECK ONLY. Detached run wrapper: /tmp/flash_zcop_nss_r6_run.sh"
  exit 0
fi

echo "flashing" > "$STATUS"
echo "Flashing $TARGET ..."
ubiformat "$TARGET" -y -f "$UBI"
echo "writing flags" > "$STATUS"
nvram set flag_ota_reboot=0
nvram set flag_boot_success=1
nvram set flag_try_sys1_failed=0
nvram set flag_try_sys2_failed=0
nvram set flag_last_success="$FLAG_BOOT"
nvram set flag_boot_rootfs="$FLAG_BOOT"
nvram commit
sync
echo "done; rebooting" > "$STATUS"
trap - EXIT
echo "Flash done; rebooting..."
reboot

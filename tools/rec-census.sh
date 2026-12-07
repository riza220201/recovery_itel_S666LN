#!/system/bin/sh
# Recovery-side census on the 6.12 kernel (run as root in PBRP/OrangeFox via adb).
echo "== id"; uname -r; getprop ro.boot.slot_suffix; getprop ro.pb.version; getprop ro.build.display.id
echo "bootmode: $(cat /proc/bootconfig 2>/dev/null | grep -i boot.mode) $(tr ' ' '\n' < /proc/cmdline | grep -i bootmode)"
echo "== modules"; lsmod | wc -l; lsmod | grep -E 'mcDrv|isee|rs4_tee|tran_fp|focaltech|panel|musb|mtu3|soc_temp|lvts|battery|gauge|ocp81375|zram' | cut -c1-60
echo "== input"; grep -E 'Name=|Handlers=' /proc/bus/input/devices
echo "== touch irq"; grep -iE 'focal|fts' /proc/interrupts
echo "== usb"; ls /sys/class/udc; getprop sys.usb.config; getprop sys.usb.state; cat /config/usb_gadget/g1/UDC 2>&1
echo "== display"; ls /sys/class/leds; cat /sys/class/leds/lcd-backlight/max_brightness /sys/class/leds/lcd-backlight/brightness 2>&1; ls /sys/class/backlight 2>&1; ls /dev/graphics /dev/dri 2>&1
echo "== power"; ls /sys/class/power_supply | tr '\n' ' '; echo; cat /sys/class/power_supply/battery/capacity /sys/class/power_supply/battery/status 2>&1
echo "== thermal"; for z in /sys/class/thermal/thermal_zone*; do printf "%s %s %s\n" ${z##*/} "$(cat $z/type)" "$(cat $z/temp 2>&1)"; done
echo "== torch"; ls /sys/class/torch /sys/class/sub_torch 2>&1
echo "== block"; grep -E 'mmcblk|sd[a-z]$' /proc/partitions; ls /dev/block/mmcblk* 2>&1
echo "== tee/crypto procs"; ps -A -o PID,LABEL,NAME 2>/dev/null | grep -iE 'mcDriver|keymint|gatekeeper|vold|tee|keystore' || ps -A | grep -iE 'mcDriver|keymint|gatekeeper|vold|tee'
echo "== crypto props"; getprop | grep -E 'ro.crypto|twrp.decrypt|rs4|spl|security_patch|version.release|hardware.gatekeeper'
echo "== mounts"; mount | grep -E ' /data | /metadata | /external_sd | /sdcard | /system_root | /vendor ' | cut -c1-140
echo "== data plaintext?"; ls /data/media/0 2>&1 | head -5
echo "== recovery.log decrypt"; grep -iE 'decrypt|fbe|keymint|keymaster|gatekeeper|metadata|spl' /tmp/recovery.log | tail -40
echo "== dmesg errors"; dmesg | grep -iE 'oops|panic|unable|fail|error' | grep -viE 'selinux|avc' | tail -40
echo "== dmesg touch/usb"; dmesg | grep -iE 'fts|focal|tran_touch|musb|udc|firmware' | tail -30
echo "== fox identity"; getprop | grep -E 'ro.orangefox|ro.build.version.release|fox_|twrp.modules.loaded|rs4\.' | head -20
echo "== sync-rom-spl.log"; cat /tmp/sync-rom-spl.log 2>&1 | tail -25
echo "== rs4-fox-sysfs.log"; cat /tmp/rs4-fox-sysfs.log 2>&1; ls -l /tmp/rs4_cpu_temp /tmp/fox_torch 2>&1; cat /tmp/rs4_cpu_temp 2>&1
echo "== module loader"; grep -E 'Attempting to load modules|ROM.s recovery module list|Loaded [0-9]+ modules|Requested modules|beforemodules|override security patch|Modules Loaded' /tmp/recovery.log | tail -12
echo "== repack/reflash/unlock lines"; grep -iE 'repack control|Unable to unlock|unlock|Flash_Current|reflash' /tmp/recovery.log | tail -10

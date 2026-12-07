#!/system/bin/sh
# itel RS4 / OrangeFox: started on twrp.modules.loaded=true, i.e. after recovery loaded
# the vendor_dlkm thermal / battery / torch drivers from the installed slot.
LOG=/tmp/rs4-fox-sysfs.log
echo "=== rs4-fox-sysfs $(date 2>/dev/null)" >>"$LOG"

# CPU temperature BY TYPE: zone numbers differ between recovery and Android and between
# kernels (battery: zone1 recovery / zone2 Android on 6.12, zone28 on 5.10).
found=""
for t in soc_max cpu_big1 soc1; do
    for z in /sys/class/thermal/thermal_zone*; do
        [ "$(cat "$z/type" 2>/dev/null)" = "$t" ] || continue
        cat "$z/temp" >/dev/null 2>&1 || continue      # 5.10 LVTS gave EINVAL here
        found="$z/temp"; break 2
    done
done
if [ -n "$found" ]; then
    ln -sf "$found" /tmp/rs4_cpu_temp && echo "cpu temp -> $found ($(cat "$found"))" >>"$LOG"
else
    echo "cpu temp: no readable soc_max/cpu_big1/soc1 zone, placeholder kept" >>"$LOG"
fi

# Torch: OrangeFox's flashlight action wants an LED-class dir (brightness, max_brightness);
# our ocp81375 driver exposes /sys/class/torch/torch/torch_level (levels 1..6, 0 = off).
T=/sys/class/torch/torch/torch_level
if [ -e "$T" ]; then
    mkdir -p /tmp/fox_torch
    ln -sf "$T" /tmp/fox_torch/brightness
    echo 6 > /tmp/fox_torch/max_brightness
    echo "torch shim -> $T" >>"$LOG"
else
    echo "torch: $T absent" >>"$LOG"
fi
exit 0

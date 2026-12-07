#!/system/bin/sh
# itel RS4 / OrangeFox: run by recovery itself (patches-fox16/0005) right before
# Format Data wipes /data, SYNCHRONOUSLY.
#
# After a decrypt with a lock-screen credential the Trustonic stack keeps files open
# on /data (mcDriverDaemon: /data/vendor/mcRegistry/TbStorage/*; keystore2: its db),
# so unmounting /data fails and Format Data stops. Nothing here needs the TEE any
# more: /data is about to be recreated, and the next boot starts the stack afresh.
LOG=/tmp/pre-format-data.log
echo "=== pre-format-data $(date) ===" >>"$LOG"

holders() {
    for p in /proc/[0-9]*; do
        n=$(ls -l "$p/fd" 2>/dev/null | grep -c ' /data/')
        [ "$n" -gt 0 ] && echo "$(basename "$p") $(cat "$p/comm" 2>/dev/null) fds=$n"
    done
}

echo "holders before:" >>"$LOG"; holders >>"$LOG"

# clients first, mobicore (the daemon the others talk through) last
for s in keystore2 vendor.gatekeeper-1-0 vendor.keymint-trustonic mobicore; do
    [ "$(getprop init.svc.$s)" = "running" ] || continue
    setprop ctl.stop "$s"
    i=0
    while [ $i -lt 30 ] && [ "$(getprop init.svc.$s)" = "running" ]; do i=$((i+1)); sleep 0.1; done
    echo "  stopped $s ($(getprop init.svc.$s)) after ${i}00 ms" >>"$LOG"
done

left=$(holders)
if [ -n "$left" ]; then
    echo "STILL holding /data:" >>"$LOG"; echo "$left" >>"$LOG"
else
    echo "no process holds /data" >>"$LOG"
fi
exit 0

#!/bin/bash
# Apply the itel RS4 patch set to an OrangeFox fox_16.0 tree. Re-run after every repo sync.
# Refuses a tree whose bootable/recovery is not the commit the patches were written on. Local
# changes are only discarded in files THESE patches touch (an older subset of this set).
set -euo pipefail
TREE="${1:?usage: apply.sh <fox_16.0 tree>}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REC="$TREE/bootable/recovery"
# Base: upstream fox_16.0 2a59df0 (12-04). Re-ported 12-07 from d141be3: 0001-0003 + 0005 apply unchanged, in order;
# 0004 (bounded SetUsbConfig after sideload) dropped -- upstream 188892b does the same (5 s restore timeout, restores
# sys.usb.config instead of waiting for MTP's state).
WANT=2a59df001b3cd201f1bcb7deda1b2ac927216467
HAVE=$(git -C "$REC" rev-parse HEAD)
[ "$HAVE" = "$WANT" ] || { echo "!! bootable/recovery is $HAVE, patches written on $WANT: re-port first" >&2; exit 2; }
OURS=$(sed -n 's|^+++ b/||p' "$HERE"/0*.patch | sort -u)
if [ -n "$(git -C "$REC" status --porcelain)" ]; then
    # fully applied = reversing the whole series (last patch first) on copies of the touched
    # files gives back exactly HEAD's versions
    tmp=$(mktemp -d); full=1
    for f in $OURS; do mkdir -p "$tmp/$(dirname "$f")"; cp "$REC/$f" "$tmp/$f"; done
    for p in $(ls -r "$HERE"/0*.patch); do (cd "$tmp" && git apply -R "$p" 2>/dev/null) || { full=0; break; }; done
    if [ $full = 1 ]; then for f in $OURS; do git -C "$REC" show "HEAD:$f" | cmp -s - "$tmp/$f" || { full=0; break; }; done; fi
    rm -rf "$tmp"
    if [ $full = 1 ]; then echo "== already applied"; exit 0; fi
    DIRTY=$(git -C "$REC" status --porcelain | awk '{print $2}' | sort -u)
    FOREIGN=$(comm -23 <(echo "$DIRTY") <(echo "$OURS"))
    [ -z "$FOREIGN" ] || { echo "!! $REC has changes outside this patch set:" >&2; echo "$FOREIGN" >&2; exit 2; }
    echo "== resetting an older application of this set: $(echo $DIRTY)"
    git -C "$REC" checkout -- $DIRTY
fi
# one at a time, in order: a later patch is written on top of an earlier one (0003 on 0001)
for p in "$HERE"/0*.patch; do
    git -C "$REC" apply --check "$p" || { echo "!! $(basename "$p") does not apply" >&2; exit 2; }
    git -C "$REC" apply "$p"
done
echo "== applied: $(ls "$HERE"/0*.patch | xargs -n1 basename | tr '\n' ' ')"
git -C "$REC" status --short

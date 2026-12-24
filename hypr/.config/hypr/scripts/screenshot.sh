#!/bin/sh
# Take a screenshot, save it to ~/Pictures/Screenshots and copy it to the
# clipboard. Only one runs at a time: if another screenshot is in progress
# (e.g. slurp is still waiting for a region), this one exits immediately.
#
#   screenshot.sh region   drag to select a region (default)
#   screenshot.sh full     every screen

LOCK="${XDG_RUNTIME_DIR:-/tmp}/hypr-screenshot.lock"
exec 9>"$LOCK"
flock -n 9 || exit 0

DIR="$HOME/Pictures/Screenshots"
IMG="$DIR/$(date +%Y-%m-%d_%H-%M-%S).png"
mkdir -p "$DIR"

case "${1:-region}" in
    full)
        grim "$IMG" || exit 1
        ;;
    region)
        # Esc in slurp cancels: no geometry, no file.
        GEOMETRY=$(slurp) || exit 0
        grim -g "$GEOMETRY" "$IMG" || exit 1
        ;;
    *)
        echo "usage: $0 [region|full]" >&2
        exit 2
        ;;
esac

# wl-copy stays running to serve the clipboard: close the lock fd for it,
# or it would hold the lock and block every later screenshot.
wl-copy --type image/png < "$IMG" 9>&-

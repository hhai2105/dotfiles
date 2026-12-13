#!/bin/bash
# Force-ends a Sunshine remote session from the local machine. It is bound to
# a Hyprland key, so it can be used while the physical monitors are dark.
#
# Use it when the Moonlight client could not end the stream properly (it
# crashed, lost the network, or Sunshine never ran disconnect.sh), which
# would otherwise leave the physical monitors off.
#
#   1. Restart Sunshine. This drops any client still connected. Sunshine is
#      relaunched with the same HEADLESS output_name, so new connections
#      keep working.
#   2. Run disconnect.sh to turn the monitors back on and move the
#      workspaces back to where they were.
#
# It is safe to run when no session is active: the monitors just get dpms-on.

DIR="$(dirname "$(readlink -f "$0")")"
. "$DIR/lib.sh"

# Ignore repeated key presses while a run is still going.
exec 9> "$STATE_DIR/end-session.lock"
flock -n 9 || exit 0

log "end-session: forced from keybind"

# --- 1. restart sunshine so the client is dropped ----------------------------
if pgrep -x sunshine >/dev/null; then
    pkill -x sunshine
    for _ in $(seq 20); do pgrep -x sunshine >/dev/null || break; sleep 0.25; done
    pkill -9 -x sunshine 2>/dev/null
fi

# --- 2. restore the local layout ---------------------------------------------
"$DIR/disconnect.sh"

# --- relaunch sunshine on the existing HEADLESS ------------------------------
HEADLESS=$(headless_name)
if [ -n "$HEADLESS" ]; then
    setsid -f sunshine "output_name=$HEADLESS" >> "$LOG" 2>&1 < /dev/null
else
    # The HEADLESS is gone, so start.sh has to create a new one.
    setsid -f "$DIR/start.sh" >> "$LOG" 2>&1 < /dev/null
fi

log "end-session: done, sunshine relaunched"
notify-send -a Sunshine "Remote session ended" "Monitors restored" 2>/dev/null

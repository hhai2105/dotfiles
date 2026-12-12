#!/bin/bash
# Runs when the Moonlight client disconnects (Sunshine global_prep_cmd "undo").
#
# Responsibilities (in order):
#   1. Resume hypridle (paused in connect.sh).
#   2. Turn every physical monitor back on (DPMS).
#   3. Move workspaces from HEADLESS back to the monitor each one came from
#      (as recorded by connect.sh). Workspaces created during the session, or
#      whose monitor is gone (layout switched meanwhile), go to the primary
#      physical monitor.
#   4. Restore each monitor's active workspace and the focused monitor.
#
# The HEADLESS monitor itself is NOT removed — it persists for the whole
# session so Sunshine's cached output_name stays valid for the next connect.

. "$(dirname "$(readlink -f "$0")")/lib.sh"

# Leave session mode first so the watcher stops pulling focus to HEADLESS.
rm -f "$SESSION_FLAG"

# --- 1. resume hypridle -----------------------------------------------------
pkill -CONT -x hypridle 2>/dev/null

# --- 2. turn the physical monitors back on ----------------------------------
PHYSICAL=$(physical_monitors)
for mon in $PHYSICAL; do
    h_dpms on "$mon" >> "$LOG" 2>&1
done

HOME_MON=$(primary_monitor)
HEADLESS=$(headless_name)
[ -f "$SESSION_STATE" ] || : > "$SESSION_STATE"

saved_monitor_for() {  # workspace -> its monitor before connect, if still present
    local m
    m=$(awk -v w="$1" '$1=="ws" && $2==w {print $3}' "$SESSION_STATE")
    if [ -n "$m" ] && echo "$PHYSICAL" | grep -qxF "$m"; then echo "$m"; else echo "$HOME_MON"; fi
}

# --- 3. move workspaces home -------------------------------------------------
if [ -n "$HEADLESS" ] && [ -n "$HOME_MON" ]; then
    for id in $(workspaces_on "$HEADLESS"); do
        h_move_ws "$id" "$(saved_monitor_for "$id")" >> "$LOG" 2>&1
    done
fi

# --- 4. restore active workspaces and focus ----------------------------------
FOCUSED_MON=$(awk '$1=="focused"{print $2}' "$SESSION_STATE")
echo "$PHYSICAL" | grep -qxF "$FOCUSED_MON" || FOCUSED_MON=$HOME_MON

while read -r _ mon ws; do
    [ "$mon" = "$FOCUSED_MON" ] && continue   # done last so focus ends there
    if [ "$(workspace_monitor "$ws")" = "$mon" ]; then
        h_focus_ws "$ws" >> "$LOG" 2>&1
    fi
done < <(awk '$1=="active"' "$SESSION_STATE")

FOCUSED_WS=$(awk -v m="$FOCUSED_MON" '$1=="active" && $2==m {print $3}' "$SESSION_STATE")
if [ -n "$FOCUSED_WS" ] && [ "$(workspace_monitor "$FOCUSED_WS")" = "$FOCUSED_MON" ]; then
    h_focus_ws "$FOCUSED_WS" >> "$LOG" 2>&1
elif [ -n "$FOCUSED_MON" ]; then
    h_focus_mon "$FOCUSED_MON" >> "$LOG" 2>&1
fi

rm -f "$SESSION_STATE"
log "Client disconnected, workspaces returned to [$(echo $PHYSICAL)]"

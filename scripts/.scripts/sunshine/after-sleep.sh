#!/bin/bash
# Runs from hypridle's after_sleep_cmd. Recovers display state so a Moonlight
# client connecting right after S3 resume sees real frames, not a black screen.
#
# Symptoms this fixes:
#   - System idles -> systemctl suspend (500s listener)
#   - User connects from Moonlight; connect.sh runs OK
#   - Remote screen stays solid black; Sunshine log shows it still "captures"
#     HEADLESS-N but Hyprland never repaints that output post-resume
#
# Root cause: after S3 the wlr virtual output exists in hyprctl but its
# scanout buffer is stale. Forcing dpms-on and bouncing focus to the headless
# monitor and back triggers Hyprland to push a fresh frame.

. "$(dirname "$(readlink -f "$0")")/lib.sh"

# Give Hyprland a beat to finish reattaching outputs after resume.
sleep 1

HEADLESS=$(headless_name)

# 1. dpms on — physical monitors only when no remote session is running.
[ -n "$HEADLESS" ] && h_dpms on "$HEADLESS" >> "$LOG" 2>&1
if [ ! -f "$SESSION_FLAG" ]; then
    for mon in $(physical_monitors); do
        h_dpms on "$mon" >> "$LOG" 2>&1
    done
fi

# 2. If HEADLESS is missing, nothing else to do here: connect.sh's
#    self-heal path will recreate it on next client connect.
if [ -z "$HEADLESS" ]; then
    log "after_sleep: no HEADLESS present (connect.sh will recreate)"
    exit 0
fi

# 3. Repaint kick — bounce focus onto HEADLESS and back. Cheap and forces
#    Hyprland to commit a new frame to the headless scanout.
BACK=$(focused_monitor)
h_focus_mon "$HEADLESS" >> "$LOG" 2>&1
sleep 0.2
[ -n "$BACK" ] && [ "$BACK" != "$HEADLESS" ] && h_focus_mon "$BACK" >> "$LOG" 2>&1

log "after_sleep: dpms-on + repaint kick on $HEADLESS"

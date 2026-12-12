#!/bin/bash
# Runs when a Moonlight/Artemis client connects (Sunshine global_prep_cmd "do").
#
# Responsibilities (in order):
#   1. Drop any active hyprlock via loginctl (NOT pkill — see history note).
#   2. Pause hypridle so the session won't lock/dim/suspend during remote use.
#   3. Remember which workspace lived on which physical monitor, then migrate
#      them all onto the persistent HEADLESS monitor.
#   4. Turn off every physical monitor (DPMS).
#
# Works with any number of physical monitors (single, extended, ...): they are
# discovered at runtime, nothing is hardcoded. disconnect.sh uses the saved
# layout to put each workspace back on the monitor it came from.
#
# The HEADLESS monitor is normally created once per session by
# start.sh, but if it's gone at connect time (post-S3 resume edge
# case) this script self-heals: recreates HEADLESS and detach-restarts
# sunshine with the new output_name.

. "$(dirname "$(readlink -f "$0")")/lib.sh"

# --- 1. unlock --------------------------------------------------------------
# Use the session-lock protocol path. SIGKILLing hyprlock would orphan
# Hyprland's ext-session-lock and strand the session on the recovery screen.
loginctl unlock-session 2>/dev/null

# --- 2. pause hypridle (SIGSTOP preserves state for SIGCONT in disconnect) --
pkill -STOP -x hypridle 2>/dev/null

# --- 3. find the persistent HEADLESS -----------------------------------------
HEADLESS=$(headless_name)

# Self-heal: if HEADLESS is missing (e.g. Hyprland tore it down across S3
# resume), recreate it AND restart sunshine with the new output_name.
# The current sunshine process spawned us, so the restart runs detached via
# setsid+nohup. Client briefly sees disconnect, then can reconnect cleanly.
if [ -z "$HEADLESS" ]; then
    log "WARNING: no HEADLESS on connect, self-healing"
    hyprctl output create headless >> "$LOG" 2>&1
    sleep 0.8
    HEADLESS=$(headless_name)
    if [ -z "$HEADLESS" ]; then
        log "ERROR: self-heal failed, could not create HEADLESS"
        exit 0
    fi
    apply_headless_rules "$HEADLESS"
    log "self-heal: recreated $HEADLESS, scheduling sunshine restart"
    setsid nohup bash -c 'sleep 0.5; pkill -x sunshine; sleep 1; exec sunshine "output_name=$1"' _ "$HEADLESS" \
        >> "$LOG" 2>&1 < /dev/null &
    exit 0
fi

apply_headless_rules "$HEADLESS"

# Defensive dpms-on for HEADLESS — covers post-S3 resume where the virtual
# output came back in dpms-off state and hypridle's after_sleep_cmd didn't
# fire (e.g. client reconnected before that script's sleep elapsed).
h_dpms on "$HEADLESS" >> "$LOG" 2>&1

# --- snapshot the physical layout for disconnect.sh --------------------------
# Skip if a session is already active (client reconnect without undo): the
# existing snapshot still describes the real local layout.
if [ ! -f "$SESSION_FLAG" ]; then
    _hj monitors "hl=sys.argv[1]
for m in d:
    if m['name']!=hl and not m.get('disabled'):
        print('active', m['name'], m['activeWorkspace']['id'])
        if m.get('focused'): print('focused', m['name'])" "$HEADLESS" > "$SESSION_STATE"
    _hj workspaces "[print('ws', w['id'], w['monitor']) for w in d if w['id']>0 and w['monitor']!=sys.argv[1]]" \
        "$HEADLESS" >> "$SESSION_STATE"
fi
touch "$SESSION_FLAG"   # from here on the watcher keeps focus off dark monitors

FOCUSED_MON=$(awk '$1=="focused"{print $2}' "$SESSION_STATE")
FOCUSED_WS=$(awk -v m="$FOCUSED_MON" '$1=="active" && $2==m {print $3}' "$SESSION_STATE")

# --- migrate every workspace from every physical monitor ---------------------
PHYSICAL=$(physical_monitors)
for mon in $PHYSICAL; do
    for id in $(workspaces_on "$mon"); do
        h_move_ws "$id" "$HEADLESS" >> "$LOG" 2>&1
    done
done

# Land the remote user on whatever they were last looking at locally.
if [ -n "$FOCUSED_WS" ] && [ "$(workspace_monitor "$FOCUSED_WS")" = "$HEADLESS" ]; then
    h_focus_ws "$FOCUSED_WS" >> "$LOG" 2>&1
else
    h_focus_mon "$HEADLESS" >> "$LOG" 2>&1
fi

# --- 4. turn off the physical monitors ---------------------------------------
if [ -z "$SUNSHINE_VD_KEEP_DPMS" ]; then   # (testing aid: leave screens on)
    for mon in $PHYSICAL; do
        h_dpms off "$mon" >> "$LOG" 2>&1
    done
fi

log "Client connected, workspaces from [$(echo $PHYSICAL)] migrated to $HEADLESS"

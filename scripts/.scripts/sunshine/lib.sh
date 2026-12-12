#!/bin/bash
# Shared helpers for the ~/.scripts/sunshine scripts. Sourced, not executed.
#
# Nothing here hardcodes a physical output name: physical monitors are
# discovered at runtime from `hyprctl monitors -j` (every enabled output that
# is not HEADLESS-*), so single-monitor, extended and "only the other
# monitor" layouts all work, and switching between them mid-session is fine.
#
# Optional user settings live in
#   ~/.config/sunshine/hyprland-virtual-display.conf
# (plain shell variables, see .config/sunshine/hyprland-virtual-display.conf).

SUNSHINE_CONF_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/sunshine"
SUNSHINE_CONF="$SUNSHINE_CONF_DIR/sunshine.conf"
LOG="$HOME/.local/share/sunshine-headless.log"
STATE_DIR="${XDG_RUNTIME_DIR:-/tmp}/sunshine-hyprland-vd"
SESSION_FLAG="$STATE_DIR/connected"
SESSION_STATE="$STATE_DIR/layout"
WATCH_PIDFILE="$STATE_DIR/watch.pid"

# --- defaults (override in hyprland-virtual-display.conf) -------------------
PHYSICAL_MONITOR=""            # force the "home" monitor; empty = auto
HEADLESS_MODE="1920x1080@60"   # resolution@refresh of the virtual display
HEADLESS_SCALE="1"
HEADLESS_POSITION=""           # empty = auto (far right of all physical outputs)
REMOTE_WORKSPACE="11"          # workspace that always lives on the headless

# shellcheck disable=SC1091
[ -f "$SUNSHINE_CONF_DIR/hyprland-virtual-display.conf" ] && \
    . "$SUNSHINE_CONF_DIR/hyprland-virtual-display.conf"

mkdir -p "$STATE_DIR" "$(dirname "$LOG")"

log() { echo "$(date -Iseconds) [sunshine/$(basename "$0")] $*" >> "$LOG"; }

# --- config provider detection (Hyprland 0.55+ Lua vs classic keywords) -----
HYPR_LUA=0
if [ "$(hyprctl dispatch 'hl.dsp.no_op()' 2>/dev/null)" = "ok" ]; then
    HYPR_LUA=1
fi

# --- monitor queries ---------------------------------------------------------
# Run a python snippet against `hyprctl <what> -j`; extra args -> sys.argv[1:].
_hj() {
    local what=$1 code=$2; shift 2
    hyprctl -j "$what" 2>/dev/null | python3 -I -c "import sys,json
d=json.load(sys.stdin)
$code" "$@"
}

headless_name() {
    _hj monitors "ms=[m['name'] for m in d if m['name'].startswith('HEADLESS')]
print(ms[0] if ms else '')"
}

# Enabled physical monitors, left-to-right then top-to-bottom.
physical_monitors() {
    _hj monitors "ms=[m for m in d if not m['name'].startswith('HEADLESS') and not m.get('disabled')]
ms.sort(key=lambda m:(m['x'],m['y']))
[print(m['name']) for m in ms]"
}

is_physical() { physical_monitors | grep -qxF "$1"; }

# The monitor workspaces go home to when we have nothing better:
# PHYSICAL_MONITOR if set and present > focused physical > left-most physical.
primary_monitor() {
    if [ -n "$PHYSICAL_MONITOR" ] && is_physical "$PHYSICAL_MONITOR"; then
        echo "$PHYSICAL_MONITOR"; return
    fi
    _hj monitors "ms=[m for m in d if not m['name'].startswith('HEADLESS') and not m.get('disabled')]
f=[m for m in ms if m.get('focused')]
ms.sort(key=lambda m:(m['x'],m['y']))
print((f or ms or [{'name':''}])[0]['name'])"
}

focused_monitor() {
    _hj monitors "f=[m['name'] for m in d if m.get('focused')]
print(f[0] if f else '')"
}

# Workspace ids (>0) on monitor $1, excluding the remote workspace.
workspaces_on() {
    _hj workspaces "[print(w['id']) for w in d if w['monitor']==sys.argv[1] and w['id']>0 and str(w['id'])!=sys.argv[2]]" \
        "$1" "$REMOTE_WORKSPACE"
}

workspace_monitor() {
    _hj workspaces "m=[w['monitor'] for w in d if str(w['id'])==sys.argv[1]]
print(m[0] if m else '')" "$1"
}

# Position far to the right of every physical output, so the cursor can never
# wander onto the invisible display (Hyprland does not let it cross gaps).
headless_position() {
    if [ -n "$HEADLESS_POSITION" ]; then echo "$HEADLESS_POSITION"; return; fi
    _hj monitors "r=[m['x']+int(m['width']/(m['scale'] or 1)) for m in d if not m['name'].startswith('HEADLESS') and not m.get('disabled')]
print(f'{max(r+[0])+10000}x0')"
}

# --- actions (both providers) -----------------------------------------------
h_monitor_rule() {   # name mode position scale
    if [ $HYPR_LUA = 1 ]; then
        hyprctl eval "hl.monitor({output=\"$1\", mode=\"$2\", position=\"$3\", scale=$4})"
    else
        hyprctl keyword monitor "$1,$2,$3,$4"
    fi
}

h_remote_ws_rule() { # headless
    if [ $HYPR_LUA = 1 ]; then
        hyprctl eval "hl.workspace_rule({workspace=\"$REMOTE_WORKSPACE\", monitor=\"$1\", default=true, persistent=true})"
    else
        hyprctl keyword workspace "$REMOTE_WORKSPACE, monitor:$1, default:true, persistent:true"
    fi
}

h_move_ws() {        # workspace monitor
    if [ $HYPR_LUA = 1 ]; then
        hyprctl dispatch "hl.dsp.workspace.move({ workspace=\"$1\", monitor=\"$2\" })"
    else
        hyprctl dispatch moveworkspacetomonitor "$1" "$2"
    fi
}

h_focus_mon() {      # monitor
    if [ $HYPR_LUA = 1 ]; then
        hyprctl dispatch "hl.dsp.focus({ monitor=\"$1\" })"
    else
        hyprctl dispatch focusmonitor "$1"
    fi
}

h_focus_ws() {       # workspace
    if [ $HYPR_LUA = 1 ]; then
        hyprctl dispatch "hl.dsp.focus({ workspace=\"$1\" })"
    else
        hyprctl dispatch workspace "$1"
    fi
}

h_dpms() {           # on|off monitor
    if [ $HYPR_LUA = 1 ]; then
        hyprctl dispatch "hl.dsp.dpms({ action=\"$1\", monitor=\"$2\" })"
    else
        hyprctl dispatch dpms "$1" "$2"
    fi
}

# --- composite helpers -------------------------------------------------------
# (Re)apply the headless monitor rule and the remote-workspace rule. Runtime
# rules are dropped on every config reload, so the watcher calls this again.
apply_headless_rules() {
    local hl=$1
    h_monitor_rule "$hl" "$HEADLESS_MODE" "$(headless_position)" "$HEADLESS_SCALE" >> "$LOG" 2>&1
    h_remote_ws_rule "$hl" >> "$LOG" 2>&1
}

# Outside a remote session, nothing but the remote workspace belongs on the
# headless. Only evicts while the remote workspace is there too, so the
# headless never ends up empty (which would spawn a fallback workspace and
# loop forever).
evict_from_headless() {
    local hl=$1 home ws
    [ -f "$SESSION_FLAG" ] && return
    home=$(primary_monitor)
    [ -z "$home" ] && return
    if [ "$(workspace_monitor "$REMOTE_WORKSPACE")" != "$hl" ]; then
        if [ -n "$(workspace_monitor "$REMOTE_WORKSPACE")" ]; then
            h_move_ws "$REMOTE_WORKSPACE" "$hl" >> "$LOG" 2>&1
        else
            return
        fi
    fi
    for ws in $(workspaces_on "$hl"); do
        log "evicting workspace $ws from $hl to $home"
        h_move_ws "$ws" "$home" >> "$LOG" 2>&1
    done
}

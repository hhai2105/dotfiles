#!/bin/bash
# Long-running Hyprland event watcher, started by start.sh.
#
# Listens on Hyprland's event socket and keeps the virtual-display setup
# consistent no matter which physical monitor layout is active:
#
#   configreloaded / monitoradded / monitorremoved
#       Runtime rules (headless mode/position, remote workspace pin) are lost
#       on every config reload, so re-apply them. Outside a remote session,
#       push any workspace that landed on the HEADLESS (e.g. because a
#       physical monitor was disabled when switching layouts) back to a
#       physical monitor. During a session, keep newly enabled physical
#       monitors dark.
#
#   focusedmon (during a remote session only)
#       If focus lands on a physical monitor (e.g. the remote user presses
#       SUPER+N for a workspace that still lives on the dark monitor), pull
#       that workspace onto the HEADLESS so it is actually visible remotely.
#
# Exits when Hyprland closes the socket.

. "$(dirname "$(readlink -f "$0")")/lib.sh"

SOCK="${XDG_RUNTIME_DIR}/hypr/${HYPRLAND_INSTANCE_SIGNATURE}/.socket2.sock"
[ -S "$SOCK" ] || { log "ERROR: no event socket at $SOCK"; exit 1; }

echo $$ > "$WATCH_PIDFILE"
log "watching $SOCK"

reconcile() {
    sleep 0.5   # let Hyprland finish applying the new layout
    local hl mon
    hl=$(headless_name)
    [ -z "$hl" ] && return   # connect.sh self-heals a missing HEADLESS
    apply_headless_rules "$hl"
    if [ -f "$SESSION_FLAG" ]; then
        for mon in $(physical_monitors); do
            h_dpms off "$mon" >> "$LOG" 2>&1
        done
    else
        evict_from_headless "$hl"
    fi
}

pull_to_headless() {  # monitor workspace-name
    local hl ws
    [ -f "$SESSION_FLAG" ] || return
    hl=$(headless_name)
    [ -z "$hl" ] || [ "$1" = "$hl" ] && return
    is_physical "$1" || return
    ws=$(_hj monitors "m=[m for m in d if m['name']==sys.argv[1]]
print(m[0]['activeWorkspace']['id'] if m else '')" "$1")
    [ -z "$ws" ] || [ "$ws" -le 0 ] 2>/dev/null && return
    log "session: workspace $ws focused on dark $1, pulling to $hl"
    h_move_ws "$ws" "$hl" >> "$LOG" 2>&1
    h_focus_ws "$ws" >> "$LOG" 2>&1
}

python3 -I -u -c '
import socket, sys
s = socket.socket(socket.AF_UNIX)
s.connect(sys.argv[1])
for line in s.makefile(encoding="utf-8", errors="replace"):
    sys.stdout.write(line)
    sys.stdout.flush()
' "$SOCK" | while IFS= read -r ev; do
    case "$ev" in
        configreloaded\>\>*|monitoradded\>\>*|monitorremoved\>\>*)
            reconcile ;;
        focusedmon\>\>*)
            data=${ev#focusedmon>>}
            pull_to_headless "${data%%,*}" "${data#*,}" ;;
    esac
done

log "event socket closed, exiting"
rm -f "$WATCH_PIDFILE"

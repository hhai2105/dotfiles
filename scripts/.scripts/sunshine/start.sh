#!/bin/bash
# Creates a persistent virtual HEADLESS display and launches Sunshine.
#
# Sunshine (wlr-capture backend) reads output_name once at process startup and
# caches it — SIGHUP and HTTP API reloads do not refresh the cached value.
# So the HEADLESS monitor must exist BEFORE we exec sunshine, and its name is
# passed as an "output_name=" command-line override. Once Sunshine is up the monitor
# stays alive for the lifetime of the session, and the connect/disconnect
# scripts only migrate workspaces in and out of it.
#
# The remote workspace (11 by default) is pinned to the HEADLESS. Keeping
# every other workspace off it is the job of watch.sh, which this
# script starts in the background; it also re-applies the runtime rules after
# config reloads and monitor (un)plugs, which Hyprland otherwise forgets.

. "$(dirname "$(readlink -f "$0")")/lib.sh"

rm -f "$SESSION_FLAG" "$SESSION_STATE"

# --- Clean any HEADLESS leftovers from a previous run ------------------------
while read -r name; do
    [ -n "$name" ] && hyprctl output remove "$name" >> "$LOG" 2>&1 && sleep 0.3
done < <(_hj monitors "[print(m['name']) for m in d if m['name'].startswith('HEADLESS')]")

# --- Create the persistent HEADLESS monitor ---------------------------------
hyprctl output create headless >> "$LOG" 2>&1
sleep 0.8

HEADLESS=$(headless_name)
if [ -z "$HEADLESS" ]; then
    log "ERROR: failed to create headless monitor"
    exec sunshine
fi
log "Headless created: $HEADLESS (physical: $(physical_monitors | tr '\n' ' '))"

apply_headless_rules "$HEADLESS"
sleep 0.3
evict_from_headless "$HEADLESS"

# --- Event watcher (one per Hyprland session) --------------------------------
if [ -f "$WATCH_PIDFILE" ]; then
    # setsid makes the watcher a process-group leader: kill it and its reader.
    kill -- "-$(cat "$WATCH_PIDFILE")" 2>/dev/null
fi
setsid -f "$(dirname "$(readlink -f "$0")")/watch.sh" \
    >> "$LOG" 2>&1 < /dev/null

# --- Launch sunshine pointed at the headless --------------------------------
# Sunshine reads output_name once at startup. Pass it on the command line
# (name=value overrides sunshine.conf) so the config file stays untouched.
exec sunshine "output_name=$HEADLESS"

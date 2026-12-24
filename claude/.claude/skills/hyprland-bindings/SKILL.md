---
name: hyprland-bindings
description: This skill should be used when the user asks to "add a keybinding", "bind a key", "hyprland shortcut", "hyprland hotkey", "add a submap", "create a submap", "remove a binding", "change a keybinding", or mentions hyprland keybinds, binds, bindm, or binde. Provides guidance for adding and managing Hyprland configuration bindings.
version: 0.2.0
---

# Hyprland Keybinds

This skill covers adding and managing keybindings in the user's Hyprland configuration. The config is written in **Lua** (Hyprland's Lua config API, `hl.*`), not the old `hyprland.conf` syntax. Bindings live in `keybinds/*.lua`.

## File Structure

```
hypr/.config/hypr/                 (stowed from ~/dotfiles/hypr/.config/hypr)
├── hyprland.lua                   # Main config; ends with require("./keybinds/*.lua")
└── keybinds/
    ├── helper.lua                 # createSubmap() helper — require it in submap files
    ├── window.lua                 # Window close/float/fullscreen, focus, workspaces, mouse
    ├── program.lua                # App launches (SUPER/CONTROL ALT), rofi menu
    ├── program_submap.lua         # "search" (SUPER+o) and "general" (SUPER+p) submaps
    ├── system.lua                 # "power" submap (SUPER+SHIFT+p), Sunshine force-end
    ├── multimedia.lua             # XF86 media/brightness keys, screenshot
    ├── monitor.lua                # Per-machine monitor focus binds (gitignored)
    └── monitor.lua.example        # Template for monitor.lua
```

Every `.lua` file in `keybinds/` is loaded automatically by the glob require, so a new file needs no extra wiring. Keep the glob as `*.lua`: a bare `*` also loads `monitor.lua.example` and the temporary files editors write while saving, which registers binds twice (e.g. a screenshot firing twice).

To check the live state, point `hyprctl` at the running instance (this shell's `HYPRLAND_INSTANCE_SIGNATURE` can be stale). The newest directory in `/run/user/1000/hypr/` is the current one. Then `hyprctl binds -j` lists binds in load order; look for the same `(submap, modmask, key)` appearing twice.

## Binding Syntax

```lua
hl.bind("KEYCOMBO", action, opts)

hl.bind("SUPER + return", hl.dsp.exec_cmd("ghostty"))
hl.bind("SUPER + SHIFT + q", hl.dsp.window.close())
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("pavolume.sh --up"), { locked = true, repeating = true })

-- A function runs several actions; call hl.dispatch() on each dispatcher
hl.bind("SUPER + SHIFT + r", function()
    hl.dispatch(hl.dsp.exec_cmd("set-random-wallpaper.sh"))
    hl.dispatch(hl.dsp.exec_cmd("killall waybar && waybar"))
end)
```

- Key combo is a single string: modifiers joined with ` + ` (`"CONTROL + ALT + w"`).
- `opts`: `locked` (works on lock screen), `repeating` (old `binde`), `mouse` (old `bindm`).
- Common dispatchers: `hl.dsp.exec_cmd(cmd)`, `hl.dsp.window.close/float/fullscreen/move/drag/resize`, `hl.dsp.focus({direction|workspace|monitor})`, `hl.dsp.workspace.toggle_special/move`, `hl.dsp.layout("cyclenext")`, `hl.dsp.dpms({action})`, `hl.dsp.submap(name)`.
- Delays: `hl.timer(fn, { timeout = 500, type = "oneshot" })`.

## Submap Pattern — always use `createSubmap`

Never write `hl.define_submap` + manual reset binds. Use the helper from `keybinds/helper.lua`:

```lua
require("keybinds/helper")

createSubmap("SUPER + p", "general", function(bind)
    bind("a", "~/.scripts/rofi/soundcard-choose", {"SUPER"})   -- string = shell command
    bind("q", hl.dsp.dpms({ action = "disable" }))              -- dispatcher
    bind("o", function() ... end)                               -- function
end)
```

`createSubmap(entryKey, name, func)` binds `entryKey` to enter the submap, then calls `func(bind)`. The `bind(key, action, prefixes, opts)` it passes:
- **always resets to the default submap first**, then runs the action — no manual reset needed;
- `prefixes` (optional) also binds `PREFIX + key` for each, e.g. `{"SUPER"}` so the key works whether or not SUPER is still held;
- a `catchall` reset is added automatically, so any unbound key leaves the submap.

Inside a submap, don't call `hl.bind` directly — it would skip the reset and leave the user stuck.

## Existing Key Mappings

**SUPER** (window.lua / program.lua): `0-9` workspace, `h`/`l` focus left/right, `j`/`k` layout cycle next/prev, `t` float, `f` fullscreen, `S` special workspace, `return` terminal, `mouse_up/down` workspace scroll, `mouse:272/273` drag/resize, `o` search submap, `p` general submap; `w`/`e` focus monitor (monitor.lua).

**SUPER + SHIFT**: `0-9` move to workspace, `q` close, `r` random wallpaper + restart waybar, `S` move to special, `p` power submap, `Escape` force-end Sunshine session; `w`/`e` move workspace to monitor.

**CONTROL + ALT** (program.lua): `w` browser, `d` obsidian, `m` discord, `g` steam, `p` Bitwarden, `s` stremio.

**ALT**: `space` rofi drun; `ALT + SHIFT + 3` full screenshot, `ALT + SHIFT + 4` region screenshot (macOS-style), both via `scripts/screenshot.sh full|region`.

**Single-instance scripts:** a script that must not run twice (like `scripts/screenshot.sh`) takes an `flock -n` on fd 9 under `$XDG_RUNTIME_DIR` and exits if the lock is taken. Close the fd (`9>&-`) for anything that outlives the script, such as `wl-copy`, which stays running to serve the clipboard. Otherwise that process keeps holding the lock and every later run is silently skipped.

**Submaps**:
- `search` (SUPER+o): `o` rofi search, `m` quickmark
- `general` (SUPER+p): `l` hyperhdr, `p` switch-monitor, `a` soundcard, `y` youtube, `b` bluetooth, `m` music, `k` killscript
- `power` (SUPER+SHIFT+p): `q` dpms off, `o` dpms on, `SUPER+M` exit Hyprland

The mappings above may drift — grep `keybinds/` for the key before picking one.

## Adding a Binding — Procedure

1. Pick the file by purpose (see File Structure); app launches → `program.lua`, window/workspace → `window.lua`, rofi/menu actions → a submap in `program_submap.lua`, power/session → `system.lua`.
2. Grep `keybinds/` for conflicts on the same combo (also within the target submap).
3. Match the file's style (program.lua uses `superMod .. " + " ..` locals; others use literal strings).
4. For submap entries use the `bind` passed into `createSubmap`, with `{"SUPER"}` prefix like the neighbouring entries.
5. Check syntax with `luac -p keybinds/*.lua`; then `hyprctl reload` and `hyprctl configerrors` (if the Hyprland socket is reachable).
6. Commit to `main` in `~/dotfiles` and push to the remote (stage only the files you changed).

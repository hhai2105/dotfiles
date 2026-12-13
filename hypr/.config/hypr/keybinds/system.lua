require("keybinds/helper")

-- Force-end a Sunshine remote session and turn the monitors back on. It is a
-- plain bind (no submap), and it also works on the lock screen, so it can be
-- pressed blind while the screens are dark.
hl.bind("SUPER + SHIFT + Escape", hl.dsp.exec_cmd("~/.scripts/sunshine/end-session.sh"), { locked = true })

createSubmap("SUPER + SHIFT + p","power", function()
    hl.bind("q", function()
        hl.timer(function()
            hl.dispatch(hl.dsp.dpms({ action = "disable" }))
        end, {timeout = 500, type = "oneshot"})
    end)

    hl.bind("o", function()
        hl.timer(function()
            hl.dispatch(hl.dsp.dpms({ action = "enable" }))
        end, {timeout = 500, type = "oneshot"})
    end)
    hl.bind("SUPER + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
    hl.bind("catchall", hl.dsp.submap("reset"))
end)


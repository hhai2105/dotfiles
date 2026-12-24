-- local superMod = "SUPER"
-- local controlMod = "CONTROL"
-- local shiftMod = "SHIFT"
-- local altMod = "ALT"

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("/home/hain/.scripts/system/pavolume.sh --up"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("/home/hain/.scripts/system/pavolume.sh --down"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("/home/hain/.scripts/system/pavolume.sh --togmute"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })

-- Requires playerctl
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-- Screenshots, like Cmd + Shift + 3/4 on macOS (Alt sits where Cmd does).
-- Saved to ~/Pictures/Screenshots and copied to the clipboard.
local function screenshot(grimArgs)
    return "IMG=~/Pictures/Screenshots/$(date +%Y-%m-%d_%H-%M-%S).png && grim " .. grimArgs .. " $IMG && wl-copy --type image/png < $IMG"
end
hl.bind("ALT + SHIFT + 3", hl.dsp.exec_cmd(screenshot("")))                 -- every screen
hl.bind("ALT + SHIFT + 4", hl.dsp.exec_cmd(screenshot("-g \"$(slurp)\""))) -- drag a region


require("keybinds/helper")

hyperhdr = "killall hyperhdr & sleep .3 && hyperhdr --pipewire"

screen = "~/.config/hypr/scripts/switch-monitor.sh"
soundcard = "~/.scripts/rofi/soundcard-choose"
youtube = "~/.scripts/rofi/rofi-youtube/rofi-youtube"
network = "~/.scripts/rofi/wifi"
bluetooth = "blueman-manager"
music = "~/.scripts/rofi/rofi-music/music.sh"
killscript = "~/.scripts/rofi/killscript.sh"


createSubmap("SUPER + o", "search", function(bind)
    bind("o", "~/.scripts/rofi/rofi-search/search search", {"SUPER"})
    bind("m", "~/.scripts/rofi/rofi-search/search quickmark", {"SUPER"})
end)

createSubmap("SUPER + p", "general", function(bind)
    bind("l", hyperhdr, {"SUPER"})
    -- rofi scripst
    bind("p", screen, {"SUPER"})
    bind("a", soundcard, {"SUPER"})
    bind("y", youtube, {"SUPER"})
    bind("b", bluetooth, {"SUPER"})
    bind("m", music, {"SUPER"})
    bind("k", killscript, {"SUPER"})
end)

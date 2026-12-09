#!/usr/bin/env bash
# Toggle Hyprland between the dwindle and scrolling layouts (SUPER+L).
# Hyprland 0.56+ uses a Lua config: `hyprctl keyword` is gone, so the live
# change goes through `hyprctl eval hl.config(...)` and the default is
# persisted in hyprland.lua so it survives `hyprctl reload`.

conf="$HOME/.config/hypr/hyprland.lua"

current=$(hyprctl getoption general:layout | awk 'NR==1 {print $2}')

case "$current" in
    dwindle)   next=scrolling; label=Scrolling ;;
    scrolling) next=dwindle;   label=Dwindle ;;
    *) notify-send "Layout toggle" "Unknown layout: ${current:-none}"; exit 1 ;;
esac

out=$(hyprctl eval "hl.config({ general = { layout = \"$next\" } })" 2>&1)
if [[ "$(hyprctl getoption general:layout | awk 'NR==1 {print $2}')" != "$next" ]]; then
    notify-send "Layout toggle failed" "$out"
    exit 1
fi

# Persist: the general.layout line (bare `layout =`, so kb_layout is untouched).
# Writing the file triggers Hyprland's autoreload, so it must already say $next.
sed -i -E "s/^(\s*layout\s*=\s*)\"(dwindle|scrolling)\"/\1\"$next\"/" "$conf"

notify-send "Layout changed: $label"

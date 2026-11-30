-- Shaders played as windows open and close, from ~/window-shaders. Loaded from hyprland.lua via
-- require("window-shaders").
--
-- Shader names: files in ~/.config/hypr/window-shaders, then the bundled ones in ~/window-shaders/shaders:
--   fade      fades and grows into place          dissolve  burns away into noise, glowing edge
--   fire      burn line with flames                pixelate  blocks that wink out
--   glitch    torn channels, jumping slices        tv        CRT switching off
--   vortex    drains into a whirlpool              ripple    rings, closing in on the middle
--   genie     pours into a point at the bottom     flip      card turning away in perspective
--   melt      drips off downwards                  snap      crumbles to glowing dust
--   aperture  camera iris closing                  blinds    slats turning shut
-- Change `open` / `close` below to any of these names; saving applies it.
-- A window rule tag picks another for one app: ws-open-<name>, ws-close-<name>, or ws-none.
-- `hyprctl windowshaders` shows what's set, compile errors and recent decisions.

local home = os.getenv("HOME")

-- loads once, later reloads leave the already loaded plugin alone
hl.plugin.load(home .. "/window-shaders/window-shaders.so")

-- The config runs once more after the plugin loads. Until then (or for good, if it can't load, say after a
-- Hyprland update before it's rebuilt with `make`) its options would be unknown keys.
local function loaded()
    for _, plugin in ipairs(hl.get_loaded_plugins()) do
        if plugin.name == "window-shaders" then
            return true
        end
    end
    return false
end

if not loaded() then
    return
end

local colors = require("colors")

hl.config({
    plugin = {
        window_shaders = {
            open  = "genie",
            close = "genie",

            -- windows next to a closing one keep their place until its effect is over, then slide into the space
            hold_layout = true,

            -- 0 = each shader's own length
            open_duration  = 0,
            close_duration = 0,

            -- glow / edge colour, follows the wallpaper through matugen
            color = colors.primary,
        },
    },
})

-- For starter-configs.sh: runs a Hyprland Lua config with a stand-in `hl`
-- that records the commands it starts, so the test can compare them with
-- what it read as text. hl.exec_cmd() is recorded as the config loads, and
-- in every function the config hands to hl (event callbacks such as
-- hl.on's), which are called once the config has loaded. os.execute and
-- io.popen are recorded as commands started some other way. Nothing is run.
--
-- Prints a line per command, KIND<TAB>FILE<TAB>COMMAND (KIND: start or
-- other), a line per callback that failed (error<TAB>FILE<TAB>MESSAGE), and
-- last "done", or "error<TAB>-<TAB>MESSAGE" if the config itself failed.
--
-- usage: lua hypr-starts.lua <config dir> <main file>

local dir, main = assert(arg[1], "usage: hypr-starts.lua <config dir> <main file>"), arg[2]
local out = io.stdout
local self = debug.getinfo(1, "S").short_src

-- The config file the call came from.
local function where()
    for level = 3, 20 do
        local info = debug.getinfo(level, "S")
        if not info then break end
        if info.what ~= "C" and info.short_src ~= self then
            return (info.short_src:match("[^/]+$"))
        end
    end
    return "?"
end

local function record(kind, text, file)
    out:write(kind, "\t", file or where(), "\t", (tostring(text):gsub("[\t\n]", " ")), "\n")
end

-- Functions handed to hl, to call once the config has loaded.
local pending = {}
local function collect(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "function" then
            pending[#pending + 1] = v
        elseif type(v) == "table" then
            for _, w in pairs(v) do
                if type(w) == "function" then pending[#pending + 1] = w end
            end
        end
    end
end

-- Anything else of hl's: any field, any call, any use as a value.
local any
any = setmetatable({}, {
    __index = function() return any end,
    __call = function(_, ...) collect(...); return any end,
    __concat = function(a, b) return tostring(a == any and "" or a) .. tostring(b == any and "" or b) end,
    __tostring = function() return "" end,
})

hl = setmetatable({
    exec_cmd = function(cmd) record("start", cmd) end,
    dsp = any, -- dispatchers are values a key runs later, not started here
}, {
    __index = function() return any end,
})

os.execute = function(cmd) record("other", cmd or "") return true end
io.popen = function(cmd) record("other", cmd or "") return nil end
os.exit = function() error("os.exit called", 2) end
package.cpath = ""
package.path = dir .. "/?.lua;" .. dir .. "/?/init.lua;" .. package.path

debug.sethook(function() error("the config ran too long", 2) end, "", 50000000)
local chunk, err = loadfile(main)
local ok = chunk ~= nil
if chunk then ok, err = xpcall(chunk, debug.traceback) end
if not ok then
    record("error", err, "-")
    return
end

-- The callbacks, and any they hand over in turn, each given stand-ins for
-- whatever it's passed (an event's window, say).
local i = 1
while i <= #pending and i <= 1000 do
    local f = pending[i]
    local info = debug.getinfo(f, "S")
    local fok, ferr = xpcall(f, debug.traceback, any, any, any)
    if not fok then record("error", ferr, (info.short_src:match("[^/]+$"))) end
    i = i + 1
end
debug.sethook()
out:write("done\n")

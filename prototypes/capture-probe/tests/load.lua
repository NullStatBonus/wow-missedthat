-- Cost of capture in busy chat, outside the game. luajit with the JIT off is closest to the game's Lua 5.1; lua5.1 also works.
-- Times compare choices with each other. They are not the game's own times: /mtprobe cost measures those.
if jit then jit.off() end
local dir = arg[0]:match("(.*/)") or "./"
local ns = {}
assert(loadfile(dir .. "../addons/MissedThatProbe/Sender.lua"))("MissedThatProbe", ns)
local clock = os.clock
local function time(label, n, fn) collectgarbage(); local s = clock(); for i = 1, n do fn(i) end
    print(("%-46s %8.2f us"):format(label, (clock() - s) / n * 1e6)) end

local line = "[Interface/AddOns/%s/Core/Module.lua]:%d: in function 'Notify'\n"
local function stack(depth, folder) local t = {} for i = 1, depth do t[i] = line:format(i == depth and folder or "Blizzard_FrameXML", i) end return table.concat(t) end
local chat = "|Hplayer:Scout-Realm:91:SAY|h[Scout]|h says: anyone selling linen cloth?"
time("player chat line rejected by its link", 1e6, function() return chat:find("|Hplayer:", 1, true) end)
time("sender from a 5 line stack", 1e5, function() return ns.FindSender(stack(5, "SomeAddon")) end)
time("sender from a 45 line stack", 2e4, function() return ns.FindSender(stack(45, "SomeAddon")) end)

local function entry(i) return { t = 1766700000 + i, a = "SomeAddon", m = "chat", c = 1, x = ("Notice %d: 3 auctions sold, 2 expired, mail waiting in Orgrimmar"):format(i) } end
local function save(list) local out = { "DB = {\n" }
    for i, e in ipairs(list) do out[#out + 1] = ("{\n[\"t\"] = %d,\n[\"a\"] = %q,\n[\"m\"] = %q,\n[\"c\"] = %d,\n[\"x\"] = %q,\n}, -- [%d]\n"):format(e.t, e.a, e.m, e.c, e.x, i) end
    out[#out + 1] = "}\n" return table.concat(out) end
print("\nentries   memory KB   per entry B   saved KB   load ms   search ms")
for _, n in ipairs({ 1000, 2000, 5000, 10000, 20000 }) do
    collectgarbage(); collectgarbage(); local before = collectgarbage("count")
    local list = {} for i = 1, n do list[i] = entry(i) end
    collectgarbage(); collectgarbage(); local used = collectgarbage("count") - before
    local text = save(list)
    local s = clock(); assert(loadstring(text))(); local load = (clock() - s) * 1000
    s = clock(); local hits = 0 for i = 1, n do if list[i].x:lower():find("orgrimmar", 1, true) then hits = hits + 1 end end
    print(("%7d %11.0f %13.0f %10.0f %9.1f %11.1f"):format(n, used, used * 1024 / n, #text / 1024, load, (clock() - s) * 1000))
end

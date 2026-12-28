-- Which drawer a line goes into, from how and when it arrives.
local ct = ...
local H = require("capture_helpers")

-- The clients give an event a different number of values, and the simulator insists on the right one.
local function fire(ctx, event, value)
    local args, ok, why = {}, nil, nil
    for n = 0, 20 do
        args[n] = n > 0 and (value or 1) or nil
        ok, why = pcall(ctx.fire, event, unpack(args, 1, n))
        if ok then return end
    end
    error(event .. ": " .. tostring(why))
end

local function start(ctx)
    H.senders(); ctx.advance(1); ctx.ns.Interest.login = nil; ctx.ns.Store.Clear()
    return ctx.ns.Store, ctx.ns.Clues
end
-- Sends one line and returns its entry.
local function say(ctx, text, ...)
    DEFAULT_CHAT_FRAME:AddMessage(text, ...); ctx.advance(1)
    local found
    for _, r in ipairs((ctx.ns.Store.View({ hidden = true }))) do if r.entry.title == text then found = r.entry end end
    return assert(found, "not recorded: " .. text)
end
local function is(ctx, e, drawer, why, guess, what)
    local d, w, g = ctx.ns.Clues.Drawer(e)
    ctx.eq(d, drawer, what .. ": drawer"); ctx.eq(w, why, what .. ": why"); ctx.eq(g == true, guess, what .. ": guess")
end

ct.test("clues: what the game did at that moment", function(ctx)
    start(ctx)
    is(ctx, say(ctx, "nothing special"), "alert", "none", true, "no clue")
    fire(ctx, "LOOT_OPENED"); is(ctx, say(ctx, "kept a sword"), "alert", "loot", false, "same frame")
    fire(ctx, "MAIL_SHOW"); ctx.advance(0.3); is(ctx, say(ctx, "sold three"), "alert", "money", false, "a moment later")
    fire(ctx, "MAIL_SHOW"); ctx.advance(2); is(ctx, say(ctx, "much later"), "alert", "none", true, "too late")
    fire(ctx, "LOOT_OPENED"); ctx.advance(0.2); fire(ctx, "QUEST_ACCEPTED"); is(ctx, say(ctx, "both"), "alert", "quests", false, "the nearest counts")
end)

ct.test("clues: an event in the frame after the line is not its reason", function(ctx)
    start(ctx)
    ProbeSender.chat("before"); ctx.advance(0.05); fire(ctx, "LOOT_OPENED"); ctx.advance(1)
    is(ctx, ctx.ns.Store.View()[1].entry, "alert", "none", true, "later event")
end)

ct.test("clues: one coincidence does not move a kind of line", function(ctx)
    start(ctx)
    for i = 1, 4 do say(ctx, "Step " .. i .. " of the guide") end
    fire(ctx, "LOOT_OPENED"); is(ctx, say(ctx, "Step 5 of the guide"), "alert", "none", true, "one in five")
    for i = 6, 16 do fire(ctx, "QUEST_ACCEPTED"); say(ctx, "Step " .. i .. " of the guide") end
    is(ctx, say(ctx, "Step 17 of the guide"), "alert", "quests", false, "most of them")
end)

ct.test("clues: a click on a window is a reply, a click in the world is not", function(ctx)
    start(ctx)
    local real, over = GetMouseFoci, {}
    GetMouseFoci = function() return over end
    local function click(text) ctx.fire("GLOBAL_MOUSE_UP", "LeftButton"); return say(ctx, text) end
    over = { UIParent }; is(ctx, click("profile saved"), "reply", "click", false, "window")
    over = { WorldFrame }; is(ctx, click("in the world"), "alert", "none", true, "world")
    over = {}; is(ctx, click("over nothing"), "alert", "none", true, "nothing")
    over = { UIParent }; fire(ctx, "LOOT_SLOT_CLEARED"); is(ctx, click("kept a ring"), "alert", "loot", false, "the game wins over the click")
    GetMouseFoci = real
end)

ct.test("clues: the error color, but not a red word", function(ctx)
    start(ctx)
    is(ctx, say(ctx, "cannot sort now", 1, 0.1, 0.1), "error", "red", false, "color of the line")
    is(ctx, say(ctx, "all is well", 0.1, 1, 0.1), "alert", "none", true, "green")
    is(ctx, say(ctx, "Bags: |cffff2020cannot sort in combat|r"), "error", "red", false, "color code to the end")
    is(ctx, say(ctx, "Sound: |cffff2020off|r"), "alert", "none", true, "one red word")
    is(ctx, say(ctx, "|cffff2020Bags|r: sorted all"), "alert", "none", true, "a red name")
end)

ct.test("clues: login lines, links, and what comes all the time", function(ctx)
    local S, C = start(ctx)
    ctx.ns.Interest.login = true; local e = say(ctx, "48 guides are loaded"); ctx.ns.Interest.login = nil
    is(ctx, e, "chat", "login", false, "login")
    for i = 1, 3 do ctx.ns.Interest.login = true; say(ctx, "Profile " .. i .. " is in use"); ctx.ns.Interest.login = nil end
    is(ctx, say(ctx, "Profile 4 is in use"), "chat", "login", false, "a login line that comes late")
    ctx.ns.Interest.late = nil; is(ctx, say(ctx, "Profile 5 is in use"), "alert", "none", true, "long after the login")
    is(ctx, say(ctx, "Look: |cffffffff|Hitem:25::|h[Worn Shortsword]|h|r"), "alert", "link", false, "item link")
    e = say(ctx, "Macro updated"); S.Look(); e.known, e.often = 3, 10
    is(ctx, e, "chat", "often", true, "often in many sessions")
    e.known = 2; is(ctx, e, "alert", "none", true, "not in many sessions")
end)

ct.test("clues: what the sender or the place says", function(ctx)
    local S = start(ctx)
    local function add(more) more.addon, more.method, more.title = "X", more.method or "chat", more.title or "t" .. math.random(1e9); return S.Add(more) end
    is(ctx, add({ type = "reply" }), "reply", "typed", false, "command")
    is(ctx, add({ type = "error" }), "error", "sent", false, "error")
    is(ctx, add({ type = "question" }), "alert", "shown", false, "question")
    is(ctx, add({ method = "raid" }), "alert", "shown", false, "raid warning")
    is(ctx, add({ type = "update" }), "chat", "sent", false, "update")
    is(ctx, add({ method = "libthatthat" }), "alert", "sent", false, "shared notice")
    is(ctx, add({ method = "error" }), "error", "area", false, "error text")
end)

ct.test("clues: the player's choice wins, for lines like it, and can be undone", function(ctx)
    local S = start(ctx)
    local a, b = say(ctx, "Macro updated 1"), say(ctx, "Macro updated 2")
    local other = say(ctx, "Something else")
    ctx.eq(S.SetRule(a, "like", "drawer", "chat"), nil, "no choice before")
    is(ctx, b, "chat", "you", false, "a line like it"); is(ctx, other, "alert", "none", true, "another kind")
    S.Load(); is(ctx, a, "chat", "you", false, "after a reload")
    S.SetRule(a, "like", "drawer", nil); is(ctx, b, "alert", "none", true, "undone")
    S.SetRule(a, "like", "drawer", "attic"); is(ctx, a, "alert", "none", true, "a drawer of a later version")
end)

ct.test("clues: only numbers are kept, and damage is dropped", function(ctx)
    local S = start(ctx)
    fire(ctx, "LOOT_OPENED"); local e = say(ctx, "secret plan")
    local found
    for _, k in pairs(S.account.known) do
        for word, n in pairs(k.seen or {}) do ctx.eq(type(n), "number", "a count"); ctx.ok(#word <= 8, "our own word: " .. word); found = found or word == "loot" end
    end
    ctx.ok(found, "counted")
    for _, k in pairs(S.account.known) do k.seen = { n = "x", loot = 1 } end
    S.Load(); is(ctx, e, "alert", "none", true, "damaged")
    for _, k in pairs(S.account.known) do k.seen = { loot = 1 } end
    S.Load(); is(ctx, e, "alert", "none", true, "no total")
end)

ct.test("clues: nothing is read from an event or a protected value", function(ctx)
    start(ctx)
    local real, asked = issecretvalue, nil
    local secret = {}
    issecretvalue = function(v) return rawequal(v, secret) or real and real(v) or false end
    fire(ctx, "CHAT_MSG_LOOT", secret); is(ctx, say(ctx, "after protected loot"), "alert", "loot", false, "the event alone")
    local foci = GetMouseFoci; GetMouseFoci = function() return secret end
    ctx.fire("GLOBAL_MOUSE_UP", "LeftButton"); is(ctx, say(ctx, "protected focus"), "alert", "none", true, "no answer")
    GetMouseFoci = foci
    local color = setmetatable({}, { __lt = function() error("compared") end, __le = function() error("compared") end, __index = function() error("read") end })
    secret = color
    is(ctx, say(ctx, "protected color", color, 0, 0), "alert", "none", true, "kept, without the color"); H.healthy(ctx)
    issecretvalue = real
end)

ct.test("clues: urgent news about an addon is an alert", function(ctx)
    local S = start(ctx)
    is(ctx, S.Add({ addon = "X", method = "libthatthat", title = "stops now", type = "status", urgency = "emergency" }), "alert", "sent", false, "emergency")
    ctx.eq(S.Summary().urgent, 1, "counted")
end)

ct.test("clues: an unread alert stays until the player looks", function(ctx)
    local S = start(ctx)
    local real = GetMouseFoci; GetMouseFoci = function() return { UIParent } end
    local e = say(ctx, "Step 1 is done")
    for i = 2, 6 do ctx.fire("GLOBAL_MOUSE_UP", "LeftButton"); say(ctx, "Step " .. i .. " is done") end
    for _ = 1, 4 do ctx.fire("GLOBAL_MOUSE_UP", "LeftButton"); say(ctx, "Step 1 is done") end
    is(ctx, e, "alert", "waits", false, "unread")
    S.Look(); is(ctx, e, "reply", "click", false, "read")
    ctx.fire("GLOBAL_MOUSE_UP", "LeftButton"); is(ctx, say(ctx, "Step 1 is done"), "reply", "click", false, "the next one")
    GetMouseFoci = real
end)

ct.test("clues: a choice for lines like it wins over the addon, also an older one", function(ctx)
    local S = start(ctx)
    local e = say(ctx, "Bank is full")
    e.addon = e.addon or "X"
    S.SetRule(e, "like", "hide", false); S.SetRule(e, "addon", "drawer", "chat")
    is(ctx, e, "alert", "you", false, "always show this line")
end)

ct.test("clues: a login line from before the counts stays out of Alerts", function(ctx)
    local S = start(ctx)
    ctx.ns.Interest.login = true; local e = say(ctx, "hello there"); ctx.ns.Interest.login = nil
    for _, k in pairs(S.account.known) do k.seen = nil end
    is(ctx, e, "chat", "login", false, "without counts")
end)

ct.test("clues: two short lines with almost the same letters are two kinds", function(ctx)
    start(ctx)
    for _ = 1, 3 do say(ctx, "Ab", 1, 0.1, 0.1) end
    is(ctx, say(ctx, "BA"), "alert", "none", true, "not the red one")
end)

ct.test("clues: an unread line that comes again in a fight counts as one for busy times", function(ctx)
    local S = start(ctx)
    say(ctx, "arrows are low"); ctx.combat(true); say(ctx, "arrows are low"); ctx.combat(false); say(ctx, "arrows are low")
    ctx.eq(#(S.View({ busy = true })), 1, "found")
end)

-- The list of known lines, and rares from SilverDragon.
local ct = ...
local H = require("capture_helpers")
local strict = { failOnError = true }

ct.test("known: every line on the list fits itself, and has a known category and urgency", strict, function(ctx)
    local K, isCategory, isUrgency, n = ctx.ns.Known, {}, {}, 0
    for _, id in ipairs(ctx.ns.CATEGORIES) do isCategory[id] = true end
    for _, id in ipairs(ctx.ns.URGENCY) do isUrgency[id] = true end
    for addon, lines in pairs(K.LINES) do
        for _, one in ipairs(lines) do
            n = n + 1
            local said = one[1]:gsub("{text}", "Some words"):gsub("{number}", "1,250"):gsub("{item}", "|cffffffff|Hitem:1::|h[Some Item]|h|r")
            ctx.eq(K.Find(addon, said), one[2], addon .. ": " .. one[1]); ctx.eq(K.Find("Another", said), nil, "only for its addon"); ctx.eq(K.Find(addon, "x" .. said .. "x") == nil or one[1]:find("^{text}") ~= nil or one[1]:find("{text}$") ~= nil, true, "the whole line")
            ctx.ok(isCategory[one[2]] and isUrgency[one[3]], "words of " .. one[1])
        end
    end
    ctx.eq(n, 24, "lines"); ctx.eq(K.Pattern("a {odd} b"), nil, "an unknown part")
end)

ct.test("known: a line on the list goes to Alerts, and the player's choice wins", strict, function(ctx)
    H.senders(); ctx.advance(1); ctx.ns.Interest.login = nil; ctx.ns.Store.Clear()
    local S = ctx.ns.Store
    ctx.ns.Known.LINES.ProbeSender = { { "ProbeSender: bags full, deleted {item}.", "loot", "high" } }
    ProbeSender.chat("ProbeSender: bags full, deleted |cffffffff|Hitem:1::|h[Cloth]|h|r."); ctx.advance(1)
    local e = S.View()[1].entry
    ctx.eq(e.listed, true, "on the list"); ctx.eq(e.category, "loot", "category"); ctx.eq(S.Urgency(e), "high", "urgency"); ctx.eq(select(2, ctx.ns.Clues.Drawer(e)), "listed", "why"); ctx.eq(ctx.ns.Toasts.On(e), true, "notice")
    S.SetRule(e, "like", "drawer", "chat"); ctx.eq(ctx.ns.Clues.Drawer(e), "chat", "the player moved it")
end)

ct.test("known: a rare from SilverDragon", strict, function(ctx)
    H.senders(); ctx.advance(1); ctx.ns.Interest.login = nil
    local S, tell = ctx.ns.Store, nil
    local ace, sink = LibStub:NewLibrary("AceAddon-3.0", 1), false
    local core = { GetMobLabel = function(_, id) return id == 7 and "Old Cliff Jumper" or UNKNOWN end, RegisterCallback = function(_, event, fn) if event == "Announce" then tell = fn end end,
        GetModule = function() return { db = { profile = { sink = sink } } } end }
    local real = ace.GetAddon
    ace.GetAddon = function(self, name, quiet) if name == "SilverDragon" then return core end end
    ctx.ns.Capture.Scan(); ace.GetAddon = real; S.Clear()
    tell("Announce", 7, 1, 0.5, 0.5, false, "sync:party:Scout"); ctx.advance(1)
    ctx.eq(#(S.View()), 1, "one"); local e = S.View()[1].entry
    ctx.eq(e.title, "Rare enemy nearby: Old Cliff Jumper", "words, without the player who found it"); ctx.eq(e.addon, "SilverDragon", "sender"); ctx.eq(ctx.ns.Toasts.On(e) and e.toasted, nil, "its own window showed it")
    tell("Announce", 8, 1, 0, 0, false, "x"); tell("Announce", 7, 1, 0, 0, true, "x"); sink = true; tell("Announce", 7, 1, 0, 0, false, "x"); ctx.advance(1); ctx.eq(S.View()[1].count, 1, "unknown, dead, or sent elsewhere")
end)

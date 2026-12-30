-- The saved history: reloads, limits, damaged data and data of other versions.
local ct = ...
local H = require("store_helpers")
local open, note, titles = H.open, H.note, H.titles

ct.test("a notice is saved, and is still there after a reload", function(ctx)
    ctx.ok(ctx.ns.Store.Add(note("Three sold", { detail = "4g", category = "money" })), "saved")
    ctx.reload()
    local rows = ctx.ns.Store.View()
    ctx.eq(titles(rows), "Three sold", "after the reload")
    ctx.eq(rows[1].entry.detail, "4g", "detail")
    ctx.eq(rows[1].entry.type, "event", "type when none is given")
    ctx.eq(rows[1].entry.urgency, "normal", "urgency when none is given")
    ctx.ok(rows[1].new, "still new")
end)

ct.test("history belongs to a character, rules to the account", function(ctx)
    local S = ctx.ns.Store
    S.SetRule(S.Add(note("One")), "addon", "hide", true)
    ctx.reload({ character = { name = "Alt" } })
    S = ctx.ns.Store
    ctx.eq(#(S.View({ hidden = true })), 0, "no history on the other character")
    ctx.eq(S.Hidden(S.Add(note("Two"))), true, "the rule also works here")
end)

ct.test("old notices go after 7 days", function(ctx)
    local S, clock = open(ctx)
    S.Add(note("Old")); S.Add(note("Again")); clock.at = clock.at + 4 * 86400
    S.Add(note("Again")); S.Add(note("Newer")); clock.at = clock.at + 4 * 86400
    ctx.eq(titles(S.View()), "Newer, Again", "only the last 7 days, and the old repeat is gone")
    ctx.eq(S.View()[2].entry.times, nil, "one time left")
    S.Add(note("Old")); ctx.eq(titles(S.View()), "Old, Newer, Again", "an expired notice starts again")
    clock.at = clock.at + 8 * 86400
    ctx.eq(S.Add(note("Old")).count, 1, "a repeat does not bring back an expired notice")
    clock.at = clock.at + 8 * 86400
    ctx.eq(S.Summary().total, 0, "the summary drops old notices too")
end)

ct.test("saved data over the limits is cut when it loads", function(ctx)
    local S, clock = open(ctx)
    for i = 1, 6 do S.Add(note("Line " .. i)) end
    local e, old = S.Add(note("Often")), clock.at - S.keep
    e.times = {}
    for i = 1, 25 do e.times[i] = clock.at end
    S.cap = 5; S.Load()
    ctx.eq(titles(S.View()), "Often x25, Line 6, Line 5, Line 4, Line 3", "newest entries"); ctx.eq(#S.View()[1].entry.times, 20, "last times")
    S.View()[1].entry.times = { old, old }; S.Load()
    ctx.eq(#(S.View()), 4, "an entry with only old times goes")
end)

ct.test("the size limit keeps the newest", function(ctx)
    local S = open(ctx)
    S.cap = 100
    for i = 1, 101 do S.Add(note("Line " .. i)) end
    local rows = S.View()
    ctx.eq(#rows, 100, "only one had to go")
    ctx.eq(rows[1].entry.title, "Line 101", "newest kept"); ctx.eq(rows[100].entry.title, "Line 2", "the oldest went")
    ctx.eq(S.Add(note("Line 1")).count, 1, "a notice that went starts again"); rows = S.View()
    ctx.eq(#MissedThatHistory.entries, #rows, "saved list matches")
end)

ct.test("damaged saved data does not stop the addon", { savedVariables = { MissedThatDB = { version = 1, rules = { addon = { SellThat = 5, KeepThat = { hide = "false", urgency = "odd", group = false } }, like = "x" } } } }, function(ctx)
    local S = ctx.ns.Store
    ctx.ns.Interest.login = nil
    ctx.eq(MissedThatDB.rules.addon.KeepThat.hide, nil, "bad choice dropped"); ctx.eq(MissedThatDB.rules.addon.KeepThat.group, false, "good choice stays")
    local good = S.Add(note("Good"))
    MissedThatHistory.entries = { [1] = 5, [3] = { title = "huge", method = "chat", type = "event", urgency = "low", at = good.at, seq = 1e20 }, [9] = good, [4] = {}, [5] = { title = "no time" }, [6] = { title = {}, at = 1, seq = 1 },
        [7] = { title = "holes", method = "chat", type = "event", urgency = "low", at = good.at, seq = 0, times = { [2] = good.at, [5] = "x", [7] = good.at } },
        [12] = { title = "future", method = "chat", type = "event", urgency = "low", at = good.at + 9e8, seq = 7 } }
    MissedThatHistory.seq, MissedThatHistory.seen = "x", 1e9
    S.Load()
    ctx.eq(titles(S.View()), "future, Good, holes x2", "good entries stay, also after a gap")
    ctx.ok(S.View()[1].at <= good.at + 60, "a time far ahead is corrected")
    local seen = S.Summary().new
    ctx.ok(S.Add(note("Next")).seq > 7, "numbers go on"); ctx.eq(S.Summary().new, seen + 1, "and count as new")
end)

ct.test("data from a newer version is left alone", { savedVariables = { MissedThatDB = { version = 9, rules = "new" }, MissedThatHistory = { version = 9, entries = "new" } } }, function(ctx)
    local S = ctx.ns.Store
    ctx.eq(S.readOnly, true, "noticed"); ctx.ok(S.Add(note("This session")), "still works now")
    ctx.reload()
    ctx.eq(MissedThatDB.version, 9, "account data"); ctx.eq(MissedThatDB.rules, "new", "rules")
    ctx.eq(MissedThatHistory.entries, "new", "history")
end)

ct.test("delete history keeps the rules", function(ctx)
    local S = open(ctx)
    S.SetRule(S.Add(note("One")), "addon", "urgency", "low"); S.Clear()
    ctx.eq(#(S.View({ hidden = true })), 0, "empty"); ctx.eq(S.Summary().new, 0, "nothing new")
    ctx.eq(S.Urgency(S.Add(note("One"))), "low", "rule kept"); ctx.eq(S.View()[1].count, 1, "counts from one")
end)

ct.test("what a later version saved stays, and counts as the default here", { savedVariables = { MissedThatDB = { version = 1, rules = { addon = { SellThat = { urgency = "critical", sound = "off", hide = true } }, like = {} } } } }, function(ctx)
    local S = open(ctx)
    local rule = MissedThatDB.rules.addon.SellThat
    ctx.eq(rule.urgency, "critical", "an unknown level stays"); ctx.eq(rule.sound, "off", "an unknown choice stays")
    local e = S.Add(note("One")); ctx.eq(S.Urgency(e), "normal", "but is not used"); ctx.eq(S.Chosen(e, "addon", "urgency"), nil, "nor shown as chosen")
    S.SetRule(e, "addon", "hide", nil); ctx.eq(MissedThatDB.rules.addon.SellThat.sound, "off", "also after a change")
    MissedThatHistory.entries = { { title = "Later", method = "chat", addon = "SellThat", type = "progress", urgency = "critical", at = e.at, seq = 1 } }
    S.Load(); e = S.View()[1].entry
    ctx.eq(e.type, "event", "type"); ctx.eq(e.urgency, "normal", "urgency")
    ctx.eq(e.later.type, "progress", "saved type"); ctx.eq(e.later.urgency, "critical", "saved urgency")
    e.later = { type = "error", urgency = "high" }; S.Load(); e = S.View()[1].entry
    ctx.eq(e.type, "error", "used once it is known"); ctx.eq(e.urgency, "high", "level too"); ctx.eq(e.later, nil, "nothing left over")
end)

ct.test("nothing is recorded while the player's choices cannot be read", { savedVariables = { MissedThatDB = { version = 9, off = { chat = true } } } }, function(ctx)
    local S = ctx.ns.Store
    for _, source in ipairs(ctx.ns.Window.SOURCES) do ctx.ok(S.off[source[1]], source[1] .. " is off") end
    ctx.eq(S.newer, "account", "the reason"); ctx.eq(MissedThatDB.off.chat, true, "the saved choice stays")
    ctx.ns.Window.Show(); ctx.advance(0.6)
    ctx.ok(ctx.ns.Window.Parts().text.none:GetText():find("newer version", 1, true), "the window says why")
end)

ct.test("a newer saved history is reported at login, and other data is not", { savedVariables = { MissedThatHistory = { version = 9 } } }, function(ctx)
    local said, real = {}, print
    print = function(...) said[#said + 1] = table.concat({ ... }, " ") end
    ctx.fire("PLAYER_LOGIN")
    ctx.eq(ctx.ns.Store.off.chat, nil, "still recorded for now")
    ctx.ns.Store.newer = nil; ctx.fire("PLAYER_LOGIN"); print = real
    local n = 0; for _, line in ipairs(said) do if line:find("newer version of MissedThat", 1, true) then n = n + 1 end end
    ctx.eq(n, 1, "said once")
end)

ct.test("a repeat and an undo keep what a later version saved, and times go forward", function(ctx)
    local S, clock = open(ctx)
    local a = S.Add(note("Same")); clock.at = clock.at + 1
    a.type, a.urgency = "progress", "critical"; S.Load()
    S.Add(note("Same")); local rows = S.View(); ctx.eq(#rows, 2, "an ordinary one stays apart"); ctx.eq(rows[2].entry.later.type, "progress", "nothing lost")
    MissedThatDB.rules.addon.SellThat = { urgency = "critical" }
    local old = S.SetRule(a, "addon", "urgency", "high"); S.SetRule(a, "addon", "urgency", old)
    ctx.eq(MissedThatDB.rules.addon.SellThat.urgency, "critical", "undo brings it back")
    S.Clear(); local x, y = S.Add(note("X")), S.Add(note("Y")); x.at = clock.at + 40; clock.at = clock.at + 10
    ctx.eq(S.Add(note("X")).at, x.at, "not before its own last time"); ctx.ok(x.times[1] <= x.times[2], "in order")
end)

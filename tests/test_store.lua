local ct = ...

-- A clock that the test moves.
local function open(ctx)
    local S = ctx.ns.Store
    local clock = { at = 1000000000 }
    S.now = function() return clock.at end
    ctx.ns.Interest.login = nil -- the time after a login is over
    S.Load()
    return S, clock
end
local function note(title, more)
    local n = { addon = "SellThat", method = "chat", title = title }
    for k, v in pairs(more or {}) do n[k] = v end
    return n
end
local function titles(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = r.entry.title .. (r.count > 1 and " x" .. r.count or "") end
    return table.concat(out, ", ")
end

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

ct.test("protected values are refused in every field", function(ctx)
    local S, real = open(ctx), issecretvalue
    local entry, why
    issecretvalue = function(v) return v == "SECRET" or v == 777 end
    for _, field in ipairs({ "addon", "name", "method", "sure", "type", "category", "title", "detail", "urgency", "result", "by", "kind", "id" }) do
        entry, why = S.Add(note("Fine", { [field] = "SECRET" }))
        ctx.eq(entry, nil, field .. " not saved"); ctx.eq(why, "protected", field .. " reason")
    end
    ctx.eq(select(2, S.Add(note("Fine", { image = 777 }))), "protected", "image")
    entry, why = S.Add(note("Fine", { sent = 777 })); ctx.eq(entry, nil, "sent not saved"); ctx.eq(why, "protected", "sent reason")
    issecretvalue = real
    ctx.eq(#(S.View({ hidden = true })), 0, "nothing saved")
end)

ct.test("protected values never reach rules or search", function(ctx)
    local S, real = open(ctx), issecretvalue
    local e = S.Add(note("Fine")); S.Add(note("Quiet", { result = "muted" }))
    issecretvalue = function(v) return v == "SECRET" end
    S.SetRule(e, "addon", "category", "SECRET")
    ctx.eq(next(MissedThatDB.rules.addon), nil, "no rule saved")
    for _, field in ipairs({ "search", "addon", "type", "urgency", "category", "hidden", "busy", "toast", "new" }) do
        ctx.eq(#(S.View({ [field] = "SECRET" })), 1, field .. " filter is ignored")
    end
    S.Look(); ctx.eq(#(S.View({ new = "SECRET" })), 1, "new filter is ignored when all is read")
    issecretvalue = real
end)

ct.test("bad notices are refused, and unknown words fall back", function(ctx)
    local S = open(ctx)
    ctx.eq(select(2, S.Add(note("  "))), "title", "blank title")
    ctx.eq(select(2, S.Add({ title = "x" })), "method", "no method")
    ctx.eq(S.Add(note("a", { type = "odd" })).type, "event", "unknown type")
    ctx.eq(S.Add(note("b", { urgency = "odd" })).urgency, "normal", "unknown urgency")
    ctx.eq(S.Add(note("c", { method = "raid" })).urgency, "high", "raid warnings start high")
    ctx.eq(S.Add(note("d", { method = "raid", urgency = "low" })).urgency, "low", "the source's own level wins")
    ctx.eq(S.Category(S.Add(note("e", { category = "later" }))), "later", "unknown category is kept")
    ctx.eq(S.Category(S.Add(note("f"))), "other", "no category")
end)

ct.test("repeats share one entry and move it to the top", function(ctx)
    local S, clock = open(ctx)
    S.Add(note("Scan done")); clock.at = clock.at + 60
    S.Add(note("Other")); clock.at = clock.at + 60
    S.Add(note("Scan done"))
    ctx.eq(titles(S.View()), "Scan done x2, Other", "grouped")
    ctx.eq(S.View()[1].at, clock.at, "newest time")
    S.Add(note("Scan done", { addon = "Auctionator" }))
    ctx.eq(#(S.View()), 3, "the same words from another addon stay apart")
    for _ = 1, 60 do S.Add(note("Scan done")) end
    local e = S.View()[1].entry
    ctx.eq(e.count, 62, "every repeat counts"); ctx.eq(#e.times, 20, "only the last times are kept")
end)

ct.test("a rule can list repeats one by one", function(ctx)
    local S, clock = open(ctx)
    local e = S.Add(note("Scan done")); clock.at = clock.at + 60
    S.Add(note("Other")); S.Look(); clock.at = clock.at + 60
    S.Add(note("Scan done"))
    S.SetRule(e, "like", "group", false)
    local rows = S.View()
    ctx.eq(titles(rows), "Scan done, Other, Scan done", "apart and in order")
    ctx.eq(rows[1].new, true, "the last one is new"); ctx.eq(rows[3].new, false, "the first one was read")
    S.Look(); S.Add(note("Scan done")); S.Add(note("Scan done"))
    local new = 0
    for _, r in ipairs(S.View()) do if r.new then new = new + 1 end end
    ctx.eq(new, 2, "two in the same second as the last look are both new")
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

ct.test("a clock that goes back does not mix up repeats", function(ctx)
    local S, clock = open(ctx)
    local e = S.Add(note("Scan done")); S.Look(); clock.at = clock.at - 3600
    S.Add(note("Scan done")); S.SetRule(e, "addon", "group", false)
    for _, when in ipairs({ "before", "after" }) do
        local rows = S.View()
        ctx.eq(#rows, 2, when .. ": two rows"); ctx.eq(rows[1].new, true, when .. ": last one new"); ctx.eq(rows[2].new, false, when .. ": first one read")
        S.Load()
    end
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

ct.test("new means since the window was closed, whatever the clock says", function(ctx)
    local S, clock = open(ctx)
    S.Add(note("Read")); S.Look()
    ctx.eq(S.Summary().new, 0, "nothing new")
    S.Add(note("Same second")); clock.at = clock.at - 3600; S.Add(note("Clock went back", { method = "raid" }))
    S.Add(note("Sure?", { type = "question", addon = "Bagnon" })); S.Add(note("Reply", { type = "reply" }))
    local sum = S.Summary()
    ctx.eq(sum.new, 3, "three new, the hidden reply does not count")
    ctx.eq(sum.urgent, 1, "urgent"); ctx.eq(sum.questions, 1, "questions"); ctx.eq(sum.addons, 2, "addons")
    S.Add(note("Read")); ctx.eq(S.Summary().new, 4, "a repeat is new again")
end)

ct.test("rules hide, change urgency and category, and can be undone", function(ctx)
    local S = open(ctx)
    local a, b = S.Add(note("Sold 3 for 1,200g")), S.Add(note("Sold 12 for 45g"))
    local c = S.Add(note("Mail is full"))
    ctx.eq(S.SetRule(a, "like", "hide", true), nil, "nothing chosen before")
    ctx.ok(not S.Hidden(S.Add(note("Sold 3 for 1,200g", { method = "raid" }))), "a raid warning with the same words stays"); S.Clear()
    a, b, c = S.Add(note("Sold 3 for 1,200g")), S.Add(note("Sold 12 for 45g")), S.Add(note("Mail is full"))
    ctx.ok(S.Hidden(a) and S.Hidden(b), "only the numbers differ"); ctx.ok(not S.Hidden(c), "other lines stay")
    local rows, hidden = S.View()
    ctx.eq(titles(rows), "Mail is full", "hidden from the list"); ctx.eq(hidden, 2, "hidden count")
    ctx.eq(#(S.View({ hidden = true })), 3, "still saved")
    S.SetRule(a, "addon", "hide", true); S.SetRule(a, "like", "hide", false)
    ctx.ok(not S.Hidden(b), "the closer rule wins, also when it says show"); ctx.ok(S.Hidden(c), "the addon rule covers the rest")
    S.SetRule(a, "addon", "hide", nil); S.SetRule(a, "like", "hide", nil)
    ctx.eq(next(MissedThatDB.rules.addon), nil, "no empty addon rule stays"); ctx.eq(next(MissedThatDB.rules.like), nil, "no empty rule stays")
    S.SetRule(c, "addon", "urgency", "high"); S.SetRule(c, "addon", "category", "money")
    ctx.eq(S.Urgency(a), "high", "urgency"); ctx.eq(S.Category(a), "money", "category"); ctx.eq(a.urgency, "normal", "the saved value stays")
    local u = S.Add({ method = "chat", title = "Nameless" })
    S.SetRule(u, "addon", "hide", true)
    ctx.ok(S.Hidden(u), "unknown sender"); ctx.eq(MissedThatDB.rules.addon[""], nil, "never a rule for every unknown sender")
end)

ct.test("command replies have their own drawer and do not count as new", function(ctx)
    local S = open(ctx)
    local e = S.Add(note("Commands: lock", { type = "reply" }))
    ctx.eq(#(S.View()), 1, "saved"); ctx.eq(ctx.ns.Clues.Drawer(e), "reply", "drawer"); ctx.eq(S.Summary().new, 0, "not counted")
    S.SetRule(e, "addon", "hide", false); ctx.eq(S.Summary().new, 1, "in Alerts by a rule")
end)

ct.test("search and filters", function(ctx)
    local S = open(ctx)
    S.Add(note("Kept |cff1eff00|Hitem:14047::|h[Runecloth]|h|r", { category = "loot", addon = "KeepThat", urgency = "low" }))
    S.Add(note("100% done (scan)", { detail = "All |T123:0|tauctions", category = "money", name = "Sell That" }))
    S.Add({ method = "raid", title = "Boss", category = "combat" })
    local function find(f) return #(S.View(f)) end
    ctx.eq(find({ search = "[RUNE" }), 1, "words inside a link, any case, no patterns")
    ctx.eq(find({ search = "14047" }), 0, "link codes are not words")
    ctx.eq(find({ search = "100% done" }), 1, "signs are plain text"); ctx.eq(find({ search = "all auctions" }), 1, "detail")
    ctx.eq(find({ search = "sell that" }), 1, "addon name"); ctx.eq(find({ search = "  " }), 3, "blank search")
    ctx.eq(find({ urgency = "normal" }), 2, "urgency or higher"); ctx.eq(find({ category = "loot" }), 1, "category")
    ctx.eq(find({ addon = "" }), 1, "unknown addon"); ctx.eq(find({ type = "question" }), 0, "type")
end)

ct.test("long text is cut between letters and loses half links", function(ctx)
    local S = open(ctx)
    ctx.eq(S.Add(note(("ü"):rep(200))).title, ("ü"):rep(127), "a split letter is left out")
    ctx.eq(S.Add(note(("a"):rep(253) .. "üb")).title, ("a"):rep(253) .. "ü", "a letter that fits stays")
    local link = "|cff1eff00|Hitem:14047::|h[Runecloth]|h|r "
    ctx.eq(S.Add(note(link:rep(20))).title:find("|", 1, true), nil, "no broken link")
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

ct.test("a notice can bring its own time, a long picture path is left out", function(ctx)
    local S, clock = open(ctx)
    local at = clock.at
    clock.at = at + 600
    ctx.eq(S.Add(note("Sent before", { sent = at })).at, at, "its own time")
    ctx.eq(S.Add(note("Now")).at, at + 600, "the usual time")
    ctx.eq(S.Add(note("Late news", { sent = at })).at, at + 600, "never before the one above it")
    ctx.eq(S.Add(note("Ahead", { sent = at + 9e6 })).at, at + 600, "never in the future")
    ctx.eq(S.Add(note("Picture", { image = ("x"):rep(300) })).image, nil, "too long"); ctx.eq(S.Add(note("Small", { image = "Interface\\Icons\\A" })).image, "Interface\\Icons\\A", "kept")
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

local ct = ...

local function start(ctx)
    local ns, clock = ctx.ns, { at = 1000000000 }
    ns.Store.now = function() return clock.at end
    ns.Interest.login = nil
    ns.Store.Load(); ns.Store.Clear()
    return ns.Store, ns.Interest, clock
end
local function note(addon, title, more)
    local n = { addon = addon, method = "chat", title = title }
    for k, v in pairs(more or {}) do n[k] = v end
    return n
end
local function titles(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = r.entry.title .. (r.count > 1 and " x" .. r.count or "") end
    return table.concat(out, " / ")
end
local function login(S, I, clock, lines)
    clock.at = clock.at + 3600
    S.Load(); I.login = true
    for _, l in ipairs(lines) do S.Add(note("Guide", l)) end
    I.login = nil; clock.at = clock.at + 60
end

ct.test("interest: login lines fold, and a line that is new there is shown first", function(ctx)
    local S, I, clock = start(ctx)
    login(S, I, clock, { "Guide: 414 guides are loaded.", "Guide: v1.1.3 loaded" })
    ctx.eq(S.Summary().new, 0, "the first login only teaches")
    login(S, I, clock, { "Guide: 414 guides are loaded.", "Guide: v1.1.3 loaded" })
    login(S, I, clock, { "Guide: 415 guides are loaded.", "Guide: v1.1.4 loaded", "Guide: The file is full." })
    local f = I.Fold((S.View()))
    ctx.eq(titles(f.stream), "Guide: The file is full.", "shown first"); ctx.eq(#f.login, 2, "two kinds folded")
    ctx.eq(S.Summary().new, 1, "badge"); S.Look()
    login(S, I, clock, { "Guide: The file is full." })
    ctx.eq(#I.Fold((S.View())).stream, 0, "known the next time")
end)

ct.test("interest: the game says when the login is over", function(ctx)
    local I = ctx.ns.Interest
    ctx.fire("PLAYER_ENTERING_WORLD", true, false); ctx.advance(21); ctx.eq(I.login, nil, "over")
    ctx.fire("PLAYER_ENTERING_WORLD", false, false); ctx.eq(I.login, nil, "a loading screen is no login")
end)

ct.test("interest: a sale is one row and does not count", function(ctx)
    local S, I, clock = start(ctx)
    local coin = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
    for i, name in ipairs({ "Pelt", "Fang", "Claw" }) do S.Add(note("Shop", "Shop: Sold |Hitem:" .. i .. "::|h[" .. name .. "]|h for 5" .. coin)) end
    S.Add(note("Shop", "Shop: Total 15" .. coin))
    local f = I.Fold((S.View()))
    ctx.eq(#f.stream, 1, "one row"); ctx.eq(f.stream[1].count, 4, "four lines"); ctx.ok(f.stream[1].entry.title:find("Total", 1, true), "the last line stands for all")
    ctx.eq(S.Summary().new, 0, "not counted")
    clock.at = clock.at + 600; S.Add(note("Shop", "Shop: Sold |Hitem:9::|h[Boots]|h for 1" .. coin)); ctx.eq(#I.Fold((S.View())).stream, 2, "a later visit")
    S.Add(note("Bags", "Bags: |Hitem:9::|h[Boots]|h fits you")); ctx.eq(S.Summary().new, 1, "one line about an item is news")
end)

ct.test("interest: one kind is one row, and often in many sessions is routine", function(ctx)
    local S, I, clock = start(ctx)
    for _, name in ipairs({ "Dink", "Khara", "Harick" }) do S.Add(note("Guide", "Guide: Targeting macro updated with: " .. name)) end
    ctx.eq(titles(I.Fold((S.View())).stream), "Guide: Targeting macro updated with: Harick x3", "one row"); ctx.eq(S.Summary().new, 1, "counts once")
    for _ = 1, 3 do S.Look(); clock.at = clock.at + 3600; S.Load(); for _, name in ipairs({ "A", "B", "C" }) do S.Add(note("Guide", "Guide: Targeting macro updated with: " .. name)) end end
    local f = I.Fold((S.View()))
    ctx.ok(#f.routine > 0, "routine now")
    S.Add(note("Water", "You are low on water (4 left)")); for _ = 1, 4 do clock.at = clock.at + 3600; S.Load(); S.Add(note("Water", "You are low on water (3 left)")) end
    ctx.ok(titles(I.Fold((S.View())).stream):find("low on water", 1, true), "a rare reminder stays")
end)

ct.test("interest: rules, urgency, questions and the setting win", function(ctx)
    local S, I = start(ctx)
    I.login = true
    local e = S.Add(note("Guide", "hello")); ctx.eq(I.Place(e), "login", "folded")
    S.SetRule(e, "like", "hide", false); ctx.eq(I.Place(e), "focus", "always show"); S.SetRule(e, "like", "hide", nil)
    S.SetRule(e, "addon", "urgency", "high"); ctx.eq(I.Place(e), "focus", "urgent"); S.SetRule(e, "addon", "urgency", nil)
    S.account.noFold = true; ctx.eq(I.Place(e), "focus", "setting"); S.account.noFold = nil
    ctx.eq(I.Place(S.Add(note("Guide", "Sure?", { type = "question" }))), "focus", "question")
    ctx.eq(I.Place(S.Add(note("Guide", "Boss!", { method = "raid" }))), "focus", "raid warning")
    ctx.eq(I.Place(S.Add(note("Mount", "Not here", { method = "error" }))), "routine", "short error text")
end)

ct.test("interest: only a few last words are ignored", function(ctx)
    local S = start(ctx)
    local function alike(a, b) return S.Like(S.Add(note("X", a))) == S.Like(S.Add(note("X", b))) end
    ctx.ok(not alike("X: Error: this", "X: Error: that"), "short words before the colon")
    ctx.ok(not alike("X: one thing", "X: another"), "only the addon before the colon")
    ctx.ok(alike("[X] Profile in use: A", "[X] Profile in use: B"), "a value after a colon")
    ctx.ok(alike("Sold |Hitem:1::|h[A]|h", "Sold |Hitem:2::|h[B]|h"), "linked names")
end)

ct.test("interest: what is known is a number, is limited, and damage is dropped", function(ctx)
    local S, I, clock = start(ctx)
    S.Add(note("X", "secret plan"))
    for h, k in pairs(S.account.known) do ctx.eq(type(h), "number", "no text"); for _, v in ipairs(k) do ctx.eq(type(v), "number", "numbers") end end
    S.account.known["x"] = 1; S.account.known[5] = { 1 }; S.account.session = "x"; S.Load()
    ctx.eq(S.account.known["x"], nil, "damaged"); ctx.eq(S.account.known[5], nil, "incomplete"); ctx.eq(S.account.session, 1, "session")
    I.cap = 3; for i = 1, 9 do clock.at = clock.at + 1; S.Add(note("X", ("word"):rep(i))) end; S.Load()
    local n = 0; for _ in pairs(S.account.known) do n = n + 1 end; ctx.eq(n, 3, "limit")
    for i = 1, 40 do S.Add(note("X", ("more"):rep(i))) end; n = 0; for _ in pairs(S.account.known) do n = n + 1 end; ctx.ok(n <= 4, "also while playing: " .. n)
    S.account.session = 1e20; S.Load(); ctx.eq(S.account.session, 1, "a damaged number")
    clock.at = clock.at + 31 * 86400; S.Load(); ctx.eq(next(S.account.known), nil, "forgotten after 30 days")
end)

ct.test("interest: an unread line stays in front when it comes again at a login", function(ctx)
    local S, I, clock = start(ctx)
    S.Add(note("Guide", "Bank is full")); login(S, I, clock, { "Bank is full" })
    ctx.eq(S.Summary().new, 1, "still counted"); S.Look()
    login(S, I, clock, { "Bank is full" }); ctx.eq(S.Summary().new, 0, "read, so it folds")
end)

ct.test("interest: seen in play is not seen at a login", function(ctx)
    local S, I, clock = start(ctx)
    login(S, I, clock, { "hello" }); login(S, I, clock, { "hello" })
    S.Add(note("Guide", "Bank is full")); S.Look()
    login(S, I, clock, { "Bank is full" }); ctx.eq(S.Summary().new, 1, "new at a login")
end)

ct.test("interest: the badge counts what the list marks", function(ctx)
    local S, I, clock = start(ctx)
    local function marks() local n = 0; for _, r in ipairs(I.Fold((S.View())).stream) do if r.counts then n = n + 1 end end return n end
    local function same(n, why) ctx.eq(S.Summary().new, n, why); ctx.eq(marks(), n, why .. ", list") end
    S.Add(note("Bags", "Got |Hitem:1::|h[A]|h")); S.Look(); S.Add(note("Bags", "Got |Hitem:2::|h[B]|h")); same(1, "read and new stay apart")
    S.Look(); local e = S.Add(note("X", "again")); S.Add(note("X", "again")); S.SetRule(e, "like", "group", false); same(2, "one by one")
    S.Look(); S.Add(note("X", "Warning 1", { urgency = "high" })); S.Add(note("X", "Warning 2")); same(2, "urgency stays apart"); ctx.eq(S.Summary().urgent, 1, "urgent")
    S.Look(); S.Add(note("X", "MoneyFrame failed")); same(1, "words are not money")
    S.Look(); S.Add(note(nil, "|Hitem:1::|h[A]|h!")); S.Add(note(nil, "?|Hitem:1::|h[A]|h")); same(2, "unknown senders do not share a row")
end)

ct.test("interest: what waits unread keeps its place and urgency", function(ctx)
    local S, I, clock = start(ctx)
    S.Add(note("Guide", "Got |Hitem:1::|h[A]|h")); login(S, I, clock, { "Got |Hitem:1::|h[A]|h" }); ctx.eq(S.Summary().new, 1, "an item")
    S.Look(); S.Add(note("X", "Warning", { urgency = "high" })); S.Add(note("X", "Warning")); ctx.eq(S.Summary().urgent, 1, "urgent")
    S.Look(); S.Add(note("X", "Warning")); ctx.eq(S.Summary().urgent, 0, "read, so the newest counts")
end)

ct.test("interest: senders known only by name stay apart, and the setting also stops rows for several", function(ctx)
    local S, I = start(ctx)
    local a, b = S.Add(note(nil, "hi", { name = "A" })), S.Add(note(nil, "hi", { name = "B" }))
    S.SetRule(a, "like", "hide", true); ctx.ok(not S.Hidden(b), "a rule for one")
    S.Look(); S.Add(note("X", "Step 1")); S.Add(note("X", "Step 2")); ctx.eq(S.Summary().new, 1, "one row")
    S.account.noFold = true; ctx.eq(S.Summary().new, 2, "each one"); S.account.noFold = nil
end)

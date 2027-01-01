-- Fights, absences and logins: what came meanwhile, and the one reminder after it.
local ct = ...
local H = require("capture_helpers")
local strict = { failOnError = true }

local function start(ctx)
    H.senders(); ctx.advance(1); ctx.ns.Interest.login = nil; ctx.ns.Store.Clear()
    local said, hidden = {}, { n = 0 }
    ctx.ns.Moments.remind = function(sum) said[#said + 1] = sum end
    ctx.ns.Moments.hide = function() hidden.n = hidden.n + 1 end
    return ctx.ns.Store, ctx.ns.Moments, said, hidden
end
local function say(ctx, text) ProbeSender.chat(text); ctx.advance(0.5) end
local function entry(ctx, text)
    for _, r in ipairs((ctx.ns.Store.View({ hidden = true }))) do if r.entry.title == text then return r.entry end end
    error("not recorded: " .. text)
end
local function titles(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = r.entry.title .. (r.count > 1 and " x" .. r.count or "") end
    return table.concat(out, ", ")
end
local function whisper(ctx, id)
    ctx.state({ incomingChat = { distribution = "WHISPER", name = "Scout", guid = "Player-1-2", lineID = id, text = "private" .. id } })
end

ct.test("moments: one reminder after a fight, with only what came in it", strict, function(ctx)
    local S, M, said = start(ctx)
    say(ctx, "before"); S.SetRule(entry(ctx, "before"), "addon", "toast", true)
    ctx.combat(true); say(ctx, "during"); say(ctx, "during"); say(ctx, "also")
    ctx.eq(#said, 0, "nothing in the fight")
    ctx.combat(false); ctx.advance(M.SETTLE + 0.5)
    ctx.eq(#said, 1, "one reminder"); ctx.eq(said[1].count, 3, "count"); ctx.eq(said[1].kind, "fight", "kind")
    say(ctx, "after"); ctx.eq(titles(M.Rows()), "also, during x2", "rows")
    ctx.advance(5); ctx.eq(#said, 1, "not again")
end)

ct.test("moments: a quick second pull goes on, and brings one reminder", strict, function(ctx)
    local S, M, said, hidden = start(ctx)
    say(ctx, "x"); S.SetRule(entry(ctx, "x"), "addon", "toast", true)
    ctx.combat(true); say(ctx, "first pull"); ctx.combat(false); ctx.advance(M.SETTLE / 2)
    ctx.combat(true); say(ctx, "second pull"); ctx.advance(M.SETTLE); ctx.eq(#said, 0, "still fighting")
    ctx.combat(false); ctx.advance(M.SETTLE + 0.5)
    ctx.eq(#said, 1, "one"); ctx.eq(said[1].count, 2, "both pulls"); ctx.eq(hidden.n, 2, "the panel closes at each pull")
end)

ct.test("moments: the same line in a fight is another entry, and history keeps both", strict, function(ctx)
    local S, M = start(ctx)
    say(ctx, "same"); ctx.combat(true); say(ctx, "same"); ctx.combat(false); ctx.advance(1)
    ctx.eq(titles(M.Rows()), "same", "only the one of the fight"); ctx.eq(#(S.View()), 2, "two entries")
    M.Look(); ctx.eq(#M.Rows(), 0, "read"); ctx.eq(S.IsNew(S.View()[1].entry), false, "read in the history too")
    ctx.eq(S.IsNew(S.View()[2].entry), true, "the older one is still new"); ctx.eq(titles(S.View({ new = true })), "same", "and the filter finds it")
    S.Load(); ctx.eq(S.IsNew(S.View()[1].entry), false, "after a reload"); ctx.eq(S.IsNew(S.View()[2].entry), true, "after a reload, older")
end)

ct.test("moments: when to remind is the player's choice", strict, function(ctx)
    local S, M, said = start(ctx)
    local function fight(text) ctx.combat(true); ctx.advance(3); -- not with the start of the fight
        say(ctx, text); ctx.combat(false); ctx.advance(M.SETTLE + 0.5) end
    fight("routine"); ctx.eq(#said, 0, "a routine line is not worth one")
    S.account.remind = "always"; M.Look(); fight("routine 2"); ctx.eq(#said, 1, "always")
    S.account.remind = "never"; M.Look(); S.SetRule(entry(ctx, "routine"), "addon", "toast", true); fight("routine 3"); ctx.eq(#said, 1, "never")
    S.account.remind = "odd"; ctx.eq(M.Mode(), "matter", "a damaged choice counts as none")
end)

ct.test("moments: being away counts as a moment", strict, function(ctx)
    local S, M, said = start(ctx)
    local real, away = UnitIsAFK, true
    UnitIsAFK = function() return away end
    say(ctx, "x"); S.SetRule(entry(ctx, "x"), "addon", "toast", true)
    ctx.fire("PLAYER_FLAGS_CHANGED", "player"); say(ctx, "while away"); ctx.advance(3); ctx.eq(#said, 0, "waits")
    away = false; ctx.fire("PLAYER_FLAGS_CHANGED", "player"); ctx.advance(M.SETTLE + 0.5)
    UnitIsAFK = real
    ctx.eq(#said, 1, "back"); ctx.eq(said[1].kind, "away", "kind"); ctx.eq(said[1].count, 1, "count")
end)

ct.test("moments: whispers are only counted, and the count is never saved", strict, function(ctx)
    local S, M, said = start(ctx)
    S.account.remind = "always"
    whisper(ctx, 301); ctx.combat(true); whisper(ctx, 302); whisper(ctx, 303); ctx.combat(false); ctx.advance(M.SETTLE + 0.5)
    ctx.eq(#said, 1, "a reminder"); ctx.eq(said[1].whispers, 2, "two came in the fight"); ctx.eq(said[1].count, 0, "no entry")
    local function find(t, seen)
        for k, v in pairs(t) do
            if tostring(k):find("private", 1, true) or tostring(v):find("private", 1, true) or tostring(v):find("Scout", 1, true) or k == "whispers" then return true end
            if type(v) == "table" and not seen[v] then seen[v] = true; if find(v, seen) then return true end end
        end
    end
    ctx.eq(find(MissedThatHistory, {}), nil, "history"); ctx.eq(find(MissedThatDB, {}), nil, "account")
    M.Look(); ctx.eq(M.Summary().whispers, 0, "looked")
end)

ct.test("needs: a kept notice survives the 7 days and the limit, until it is done", strict, function(ctx)
    local S = ctx.ns.Store
    local clock = { at = 1000000000 }
    S.now = function() return clock.at end
    ctx.ns.Interest.login = nil; S.Load(); S.Clear()
    local e = S.Add({ addon = "SellThat", method = "chat", title = "Keep me" })
    local n = S.Keep(e, "player"); ctx.eq(S.Kept(e), n, "kept"); ctx.eq(S.Keep(e, "player").nr, n.nr, "twice is once")
    clock.at = clock.at + 8 * 86400; S.Load()
    ctx.eq(#(S.View({ hidden = true })), 0, "gone from the history"); ctx.eq(S.Needs()[1].title, "Keep me", "still needs you")
    S.Done(n.nr); ctx.eq(#S.Needs(), 0, "done")
end)

ct.test("needs: keys, expiry, limits and damaged data", strict, function(ctx)
    local S = ctx.ns.Store
    local clock = { at = 1000000000 }
    S.now = function() return clock.at end
    ctx.ns.Interest.login = nil; S.Load(); S.Clear()
    local function add(addon, title, key) return S.Add({ addon = addon, method = "chat", title = title, key = key }) end
    S.Keep(add("A", "one", "k"), "addon", clock.at + 100); S.Keep(add("A", "one again", "k"), "addon", clock.at + 50); S.Keep(add("B", "other", "k"), "addon")
    ctx.eq(#S.Needs(), 2, "one for each addon and key"); ctx.eq(S.Needs()[1].title, "one again", "newest words, and what runs out first on top")
    clock.at = clock.at + 60; ctx.eq(S.RanOut(S.Needs()[1]), true, "ran out"); ctx.eq(#S.Needs(), 2, "still listed")
    clock.at = clock.at + S.ranOutFor; ctx.eq(#S.Needs(), 1, "then it goes")
    ctx.eq(S.DoneKey("A", "k"), nil, "another addon's key is out of reach"); ctx.ok(S.DoneKey("B", "k"), "its own")
    local why
    for i = 1, 51 do why = select(2, S.Keep(add("A", "n" .. i, "n" .. i), "addon")) end
    ctx.eq(#S.Needs(), 50, "one addon cannot fill the list"); ctx.eq(why, "full", "reason")
    ctx.ok(S.Keep(add("A", "mine"), "player"), "the player still can")
    table.insert(MissedThatHistory.needs, { title = 5 }); table.insert(MissedThatHistory.needs, "x"); S.Load(); ctx.eq(#S.Needs(), 51, "damaged ones are left out")
end)

ct.test("moments: after a reload in a fight, notices wait as well", strict, function(ctx)
    local S, M, said = start(ctx)
    local real, fighting = UnitAffectingCombat, true
    UnitAffectingCombat = function() return fighting end
    S.account.remind = "always"; ctx.fire("PLAYER_ENTERING_WORLD", false, true); ctx.eq(M.Paused(), true, "in a fight")
    say(ctx, "x"); ctx.advance(3); ctx.eq(#said, 0, "waits"); fighting = false; ctx.fire("PLAYER_REGEN_ENABLED"); ctx.advance(M.SETTLE + 0.5); ctx.eq(said[1] and said[1].count, 1, "then the reminder")
    UnitAffectingCombat = real
end)

ct.test("moments: a login tells what runs out soon, also when a fight was not looked at", strict, function(ctx)
    local S, M, said = start(ctx)
    ctx.combat(true); ctx.combat(false); ctx.advance(3); ctx.ok(S.Pending(), "an old fight")
    S.Keep(S.Add({ addon = "A", method = "chat", title = "soon" }), "player", S.now() + 3600); M.Login(); ctx.advance(M.SETTLE + 0.5)
    ctx.eq(said[1] and said[1].due, 1, "told"); ctx.eq(said[1].first.title, "soon", "which one")
end)

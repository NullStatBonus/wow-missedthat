-- What the rubric chooses when the player did not.
local ct = ...
local H = require("toast_helpers")
local start, say, entry, quest = H.start, H.say, H.entry, H.quest
local strict = { failOnError = true }

ct.test("toasts: the rubric shows what usually comes with a game event, not a coincidence or a guess", strict, function(ctx)
    local S, T, sent = start(ctx, true); ctx.eq(T.PAUSE, 300, "5 minutes")
    say(ctx, "no clue"); say(ctx, "no clue"); ctx.eq(#sent, 0, "a guess stays quiet")
    quest(ctx, "Quest 1 done"); ctx.eq(#sent, 1, "the first one can be the only one"); ctx.eq(sent[1].title, "Quest 1 done", "its text")
    quest(ctx, "Quest 2 done"); quest(ctx, "Quest 3 done"); ctx.eq(#sent, 1, "not again at once")
    -- The pause counts from the toast that was shown. A line that stayed quiet does not start it again.
    ctx.advance(sent.first + 298 - GetTime()); quest(ctx, "Quest 4 done"); ctx.eq(#sent, 1, "quiet until the pause is over")
    ctx.ok(GetTime() < sent.first + 300, "asked before its end")
    ctx.advance(sent.first + 300.1 - GetTime()); quest(ctx, "Quest 5 done"); ctx.eq(#sent, 2, "again later"); ctx.eq(sent[2].title, "Quest 5 done", "the one after the pause")
    ctx.eq(#(S.View({ search = "Quest" })), 5, "all of them are in the history")
    ctx.combat(true); ctx.combat(false); say(ctx, "a wolf died"); ctx.eq(#sent, 2, "fights come often, so once can be a coincidence")
    ctx.combat(true); ctx.combat(false); say(ctx, "a wolf died"); ctx.eq(#sent, 3, "twice is a reason")
end)

ct.test("toasts: the player's choice wins over the rubric, and both switches count", strict, function(ctx)
    local S, T, sent = start(ctx)
    S.account.noAutoToasts = true; quest(ctx, "Quest 1 done"); S.account.noAutoToasts = nil; local e = entry(ctx, "Quest 1 done")
    S.SetRule(e, "addon", "toast", false); quest(ctx, "Quest 2 done"); ctx.eq(#sent, 0, "off for the addon")
    S.SetRule(e, "like", "toast", true); quest(ctx, "Quest 3 done"); quest(ctx, "Quest 4 done"); ctx.eq(#sent, 2, "a line that was chosen has no pause")
    S.SetRule(e, "like", "toast", nil); S.SetRule(e, "addon", "toast", nil); ctx.advance(T.PAUSE)
    S.account.noAutoToasts = true; quest(ctx, "Quest 5 done"); ctx.eq(#sent, 2, "no automatic toasts"); S.account.noAutoToasts = nil
    S.account.noToasts = true; quest(ctx, "Quest 6 done"); ctx.eq(#sent, 2, "no toasts at all"); S.account.noToasts = nil
    quest(ctx, "Quest 7 done"); ctx.eq(#sent, 3, "on again")
end)

ct.test("toasts: what an addon says for the first time at login shows, its routine does not", strict, function(ctx)
    local S, T, sent = start(ctx)
    local I = ctx.ns.Interest
    I.login = true
    for i = 1, 3 do S.account.session = S.account.session + 1; say(ctx, "Loaded") end
    ctx.eq(#sent, 0, "routine"); say(ctx, "Your auction was undercut"); ctx.eq(#sent, 1, "new"); I.login = nil
end)

ct.test("toasts: an automatic line does not push out one that was chosen", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "chosen"); S.SetRule(entry(ctx, "chosen"), "like", "toast", true)
    ctx.combat(true); ctx.advance(1); say(ctx, "chosen"); quest(ctx, "Quest 1 done"); ctx.combat(false); ctx.advance(1)
    ctx.eq(#sent, 1, "one"); ctx.eq(sent[1].title, "chosen", "the chosen one")
end)

ct.test("toasts: the pause starts only with an automatic toast that was shown", strict, function(ctx)
    local S, T, sent = start(ctx)
    S.account.noAutoToasts = true; quest(ctx, "Quest 1 done"); S.account.noAutoToasts = nil
    local e, source = entry(ctx, "Quest 1 done"), ctx.ns.OnScreen.Source()
    S.SetRule(e, "like", "toast", true); quest(ctx, "Quest 2 done"); S.SetRule(e, "like", "toast", nil); ctx.eq(#sent, 1, "by choice")
    local real = source.Send; source.Send = function() return false, "full" end; quest(ctx, "Quest 3 done"); source.Send = real
    quest(ctx, "Quest 4 done"); ctx.eq(#sent, 2, "no pause yet"); quest(ctx, "Quest 5 done"); ctx.eq(#sent, 2, "now")
end)

ct.test("toasts: an addon that the player calls urgent still has the pause", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "first"); S.SetRule(entry(ctx, "first"), "addon", "urgency", "high")
    say(ctx, "one"); say(ctx, "two"); say(ctx, "three"); ctx.eq(#sent, 1, "one toast")
end)

ct.test("toasts: a login stays quiet without automatic toasts, and what was new there is not new later", strict, function(ctx)
    local S, T, sent = start(ctx)
    local I = ctx.ns.Interest
    I.login = true
    for i = 1, 3 do S.account.session = S.account.session + 1; say(ctx, "Loaded") end
    S.account.noAutoToasts = true; S.SetRule(entry(ctx, "Loaded"), "addon", "toast", true)
    say(ctx, "Undercut"); ctx.eq(#sent, 0, "the addon as a whole is quiet at a login")
    S.SetRule(entry(ctx, "Loaded"), "addon", "toast", nil); S.account.noAutoToasts = nil
    I.login = nil; ctx.advance(T.PAUSE); say(ctx, "Undercut"); ctx.eq(#sent, 0, "not new any more")
end)

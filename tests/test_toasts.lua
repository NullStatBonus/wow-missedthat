-- Lines from other addons as toasts, only where the player turned that on.
local ct = ...
local H = require("capture_helpers")
local strict = { failOnError = true }

-- What went to the screen, without the samples of the settings page.
local function start(ctx)
    H.senders(); ctx.advance(1); ctx.ns.Interest.login = nil; ctx.ns.Store.Clear()
    local sent, source = {}, ctx.ns.OnScreen.Source()
    assert(source, "no shared notices")
    local real = source.Send
    source.Send = function(n)
        local ok, why = real(n)
        assert(ok and why == nil, "not shown: " .. tostring(why)); sent[#sent + 1] = n
        return ok, why
    end
    return ctx.ns.Store, ctx.ns.Toasts, sent
end
local function say(ctx, text) ProbeSender.chat(text); ctx.advance(1) end
local function entry(ctx, text)
    for _, r in ipairs((ctx.ns.Store.View({ hidden = true }))) do if r.entry.title == text then return r.entry end end
    error("not recorded: " .. text)
end

ct.test("toasts: nothing shows until the player asks, then lines like it do", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "Step 1 done"); ctx.eq(#sent, 0, "off by default")
    S.SetRule(entry(ctx, "Step 1 done"), "like", "toast", true)
    say(ctx, "Step 2 done"); ctx.eq(#sent, 1, "one toast"); ctx.eq(sent[1].title, "Step 2 done", "its text")
    say(ctx, "Another line"); ctx.eq(#sent, 1, "another kind stays quiet")
    ctx.eq(#(S.View({ search = "Step 2" })), 1, "saved once, the toast is not saved again")
    S.SetRule(entry(ctx, "Step 1 done"), "like", "toast", nil); say(ctx, "Step 3 done"); ctx.eq(#sent, 1, "off again")
end)

ct.test("toasts: many lines at once are one toast", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "first"); S.SetRule(entry(ctx, "first"), "addon", "toast", true)
    for i = 1, 5 do ProbeSender.chat("sold " .. i) end
    ctx.advance(1); ctx.eq(#sent, 1, "one"); ctx.eq(sent[1].title, "sold 5", "the newest"); ctx.ok(sent[1].detail:find("5", 1, true), "says how many: " .. sent[1].detail)
end)

ct.test("toasts: a fight and a login are quiet, but not for what is urgent", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "first"); local e = entry(ctx, "first"); S.SetRule(e, "addon", "toast", true)
    ctx.combat(true); say(ctx, "in the fight"); ctx.eq(#sent, 0, "waits"); ctx.combat(false); ctx.advance(1); ctx.eq(#sent, 1, "after the fight")
    S.SetRule(e, "addon", "urgency", "high"); ctx.combat(true); say(ctx, "danger"); ctx.eq(#sent, 2, "urgent at once"); ctx.combat(false); ctx.advance(1)
    S.SetRule(e, "addon", "urgency", nil)
    ctx.ns.Interest.login = true; say(ctx, "loaded"); ctx.eq(#sent, 2, "a whole addon is quiet at a login")
    S.SetRule(e, "like", "toast", true); say(ctx, "first"); ctx.eq(#sent, 3, "a line that was chosen is not"); ctx.ns.Interest.login = nil
end)

ct.test("toasts: what is on screen already, hidden, or switched off is not shown", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "first"); local e = entry(ctx, "first"); S.SetRule(e, "addon", "toast", true)
    ProbeSender.raid("in the middle"); ctx.advance(1); ctx.eq(#sent, 0, "large text"); ctx.ok(not T.Can(entry(ctx, "in the middle")), "not offered")
    S.SetRule(e, "like", "hide", true); say(ctx, "first"); ctx.eq(#sent, 0, "hidden"); S.SetRule(e, "like", "hide", nil)
    S.account.noToasts = true; say(ctx, "second"); ctx.eq(#sent, 0, "all off"); S.account.noToasts = nil
    say(ctx, "third"); ctx.eq(#sent, 1, "on")
end)

ct.test("toasts: an error in the library does not reach the other addon", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "first"); S.SetRule(entry(ctx, "first"), "addon", "toast", true)
    local calls, before = 0, ctx.ns.Capture.errors
    ctx.ns.OnScreen.Source().Send = function() calls = calls + 1; error("broken") end
    say(ctx, "second"); ctx.eq(calls, 1, "tried"); ctx.eq(ctx.ns.Capture.errors, before + 1, "contained"); ctx.eq(#(S.View({ search = "second" })), 1, "still saved")
end)

ct.test("toasts: turned on from the row and from the details", strict, function(ctx)
    local S, T, sent = start(ctx)
    local W = ctx.ns.Window
    say(ctx, "a line"); W.Show(); ctx.advance(0.6)
    local b = W.Parts().list.buttons[1]
    ctx.ok(b.toast.frame:IsShown(), "offered"); b.toast.buttons[1]:Click(); ctx.advance(0.6)
    ctx.eq(S.Rule(entry(ctx, "a line"), "toast"), true, "on"); ctx.ok(b.toast.GetText():find("on", 1, true), b.toast.GetText())
    W.Parts().foot.undo.buttons[1]:Click(); ctx.eq(S.Rule(entry(ctx, "a line"), "toast"), nil, "undone"); ctx.advance(0.6)
    b:Click(); ctx.advance(0.1); W.Parts().rule.toast.buttons[2]:Click(); say(ctx, "from this addon"); ctx.eq(#sent, 1, "for the whole addon")
end)

ct.test("toasts: one that was turned off while it waited does not come", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "first"); local e = entry(ctx, "first")
    for _, off in ipairs({ function() S.SetRule(e, "addon", "toast", false) end, function() S.account.noToasts = true end }) do
        S.SetRule(e, "addon", "toast", true); ctx.combat(true); say(ctx, "held"); off(); ctx.combat(false); ctx.advance(1)
        ctx.eq(#sent, 0, "nothing after the fight")
    end
end)

ct.test("toasts: the most urgent line of a burst wins, and a held line is not lost to it", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "first"); S.SetRule(entry(ctx, "first"), "addon", "toast", true)
    say(ctx, "worst"); say(ctx, "bad"); sent[2], sent[1] = nil, nil
    S.SetRule(entry(ctx, "worst"), "like", "urgency", "emergency"); S.SetRule(entry(ctx, "bad"), "like", "urgency", "high")
    ProbeSender.chat("worst"); ProbeSender.chat("bad"); ctx.advance(1); ctx.eq(#sent, 1, "one"); ctx.eq(sent[1].title, "worst", "the emergency")
    ctx.combat(true); say(ctx, "held"); say(ctx, "worst"); ctx.eq(#sent, 2, "urgent now"); ctx.combat(false); ctx.advance(1)
    ctx.eq(#sent, 3, "both came"); ctx.eq(sent[3].title, "held", "after the fight")
end)

ct.test("toasts: samples and new groups leave them alone", strict, function(ctx)
    local S, T, sent = start(ctx)
    local N, results = ctx.ns.OnScreen, {}
    LibStub("LibThatThat-1.0").ObserveNotices("ToastTest", function(event, r) if r.type == "line" then results[#results + 1] = event end end)
    say(ctx, "first"); S.SetRule(entry(ctx, "first"), "like", "toast", true); say(ctx, "first"); ctx.eq(#sent, 1, "shown")
    N.Sample(); N.Place("combat", "*new"); N.Arrange("corner"); N.Undo(); ctx.advance(0.2)
    for _, event in ipairs(results) do ctx.ok(event ~= "cancelled", "not withdrawn") end
    ctx.ok(#results > 0, "heard")
end)

ct.test("toasts: a library that was replaced is asked again", strict, function(ctx)
    local N, real = ctx.ns.OnScreen, ctx.ns.LTTProvider
    local first = N.Source(); ctx.eq(N.Source(), first, "kept")
    ctx.ns.LTTProvider = function() return nil, "gone" end; ctx.eq(N.Source(), nil, "gone")
    local other = {}; ctx.ns.LTTProvider = function() return { RegisterNotices = function() return other end } end
    ctx.eq(N.Source(), other, "the new one"); ctx.ns.LTTProvider = real
end)

-- The clients give an event a different number of values, and the simulator insists on the right one.
local function fire(ctx, event)
    for n = 0, 20 do
        local args = {}; for i = 1, n do args[i] = 1 end
        if pcall(ctx.fire, event, unpack(args, 1, n)) then return end
    end
    error(event)
end
local function quest(ctx, text) fire(ctx, "QUEST_ACCEPTED"); say(ctx, text) end

ct.test("toasts: the rubric shows what usually comes with a game event, not a coincidence or a guess", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "no clue"); say(ctx, "no clue"); ctx.eq(#sent, 0, "a guess stays quiet")
    quest(ctx, "Quest 1 done"); ctx.eq(#sent, 1, "the first one can be the only one"); ctx.eq(sent[1].title, "Quest 1 done", "its text")
    quest(ctx, "Quest 2 done"); quest(ctx, "Quest 3 done"); ctx.eq(#sent, 1, "not again at once")
    ctx.advance(T.PAUSE); quest(ctx, "Quest 4 done"); ctx.eq(#sent, 2, "again later")
    ctx.eq(#(S.View({ search = "Quest" })), 4, "all of them are in the history")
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

ct.test("toasts: turning an automatic one off is one click, undo brings it back, and it counts as a miss", strict, function(ctx)
    local S, T, sent = start(ctx)
    local W = ctx.ns.Window
    quest(ctx, "Quest 1 done"); quest(ctx, "Quest 2 done"); W.Show(); ctx.advance(0.6)
    local b, e = W.Parts().list.buttons[1], entry(ctx, "Quest 2 done")
    ctx.ok(b.toast.GetText():find("on", 1, true), "says on"); ctx.eq(S.Rule(e, "toast"), nil, "no choice yet")
    b.toast.buttons[1]:Click(); ctx.advance(0.6); ctx.eq(S.Rule(e, "toast"), false, "off"); ctx.eq(S.account.judged["toast.quests.wrong"], 1, "counted")
    W.Parts().foot.undo.buttons[1]:Click(); ctx.eq(S.Rule(e, "toast"), nil, "automatic again"); ctx.eq(S.account.judged["toast.quests.wrong"], 0, "not counted")
    b:Click(); ctx.advance(0.1); W.Parts().rule.toast.buttons[3]:Click(); ctx.eq(T.On(e), false, "off in the details")
    W.Parts().rule.toast.buttons[1]:Click(); ctx.eq(T.On(e), true, "automatic in the details")
end)

ct.test("toasts: a row click is a choice that stays when the rubric changes, and undo brings back what was", strict, function(ctx)
    local S, T, sent = start(ctx)
    local W = ctx.ns.Window
    quest(ctx, "Quest 1 done"); W.Show(); ctx.advance(0.6)
    local b, e = W.Parts().list.buttons[1], entry(ctx, "Quest 1 done")
    b.toast.buttons[1]:Click(); ctx.advance(0.6); b.toast.buttons[1]:Click(); ctx.advance(0.6)
    ctx.eq(S.Rule(e, "toast"), true, "on by choice"); S.account.noAutoToasts = true; ctx.eq(T.On(e), true, "stays on")
    W.Parts().foot.undo.buttons[1]:Click(); ctx.eq(S.Rule(e, "toast"), false, "off as before")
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

ct.test("toasts: an addon that sends shared notices decides itself, but the player still wins", strict, function(ctx)
    local S, T, sent = start(ctx)
    local own = assert(LibStub("LibThatThat-1.0").RegisterNotices("ProbeSender", { title = "ProbeSender", saved = {} }))
    quest(ctx, "Quest 1 done"); ctx.eq(#sent, 0, "left to the addon")
    S.SetRule(entry(ctx, "Quest 1 done"), "like", "toast", true); quest(ctx, "Quest 2 done"); ctx.eq(#sent, 1, "by choice")
    S.SetRule(entry(ctx, "Quest 1 done"), "like", "toast", nil); own.Release(); quest(ctx, "Quest 3 done"); ctx.eq(#sent, 2, "it left, so the rubric decides")
end)

ct.test("toasts: a LibSink message that went only to chat is a notice, one on screen or turned off is not", strict, function(ctx)
    local S, T, sent = start(ctx)
    for _, where in ipairs({ "UIErrorsFrame", "RaidWarning", "None", "MissedThat" }) do ProbeSender.sink("to " .. where, where); ctx.advance(1) end
    ctx.eq(#sent, 0, "on screen, or the player wants none")
    fire(ctx, "QUEST_ACCEPTED"); ProbeSender.sink("quest on screen", "UIErrorsFrame"); ctx.advance(1); ctx.eq(#sent, 0, "a game event does not repeat it")
    ProbeSender.sink("Trade time ends", "ChatFrame"); ctx.advance(1); ctx.eq(#sent, 1, "the addon called it a notice"); ctx.eq(sent[1].title, "Trade time ends", "its text")
    ctx.eq(select(2, ctx.ns.Clues.Drawer(entry(ctx, "Trade time ends"))), "notice", "says why")
    ProbeSender.sink("Trade time ends", "ChatFrame"); ctx.advance(T.PAUSE)
    ProbeSender.sink("Trade time ends", "RaidWarning"); ctx.advance(1); ctx.eq(#sent, 1, "on screen from now on")
end)

ct.test("toasts: other lines of an addon that uses LibToast or LibSink are left to it", strict, function(ctx)
    for _, how in ipairs({ "toast", "sink" }) do
        local S, T, sent = start(ctx)
        quest(ctx, "Quest 1 done"); ctx.eq(#sent, how == "toast" and 1 or 0, how .. ": before")
        ProbeSender[how]("hello", "UIErrorsFrame"); ctx.advance(T.PAUSE); quest(ctx, "Quest 2 done"); ctx.eq(#sent, how == "toast" and 1 or 0, how .. ": after")
    end
end)

ct.test("toasts: a held line that was turned off does not block the next one", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "chosen"); local e = entry(ctx, "chosen"); S.SetRule(e, "like", "toast", true)
    ctx.combat(true); ctx.advance(1); say(ctx, "chosen"); S.SetRule(e, "like", "toast", false); quest(ctx, "Quest 1 done"); ctx.combat(false); ctx.advance(1)
    ctx.eq(#sent, 1, "one"); ctx.eq(sent[1].title, "Quest 1 done", "the one that is still wanted")
end)

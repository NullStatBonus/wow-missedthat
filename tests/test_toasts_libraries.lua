-- Toasts beside addons that use a notice library, and our own library.
local ct = ...
local H = require("toast_helpers")
local start, say, entry, fire, quest = H.start, H.say, H.entry, H.fire, H.quest
local strict = { failOnError = true }

ct.test("toasts: an error in the library does not reach the other addon", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "first"); S.SetRule(entry(ctx, "first"), "addon", "toast", true)
    local calls, before = 0, ctx.ns.Capture.errors
    ctx.ns.OnScreen.Source().Send = function() calls = calls + 1; error("broken") end
    say(ctx, "second"); ctx.eq(calls, 1, "tried"); ctx.eq(ctx.ns.Capture.errors, before + 1, "contained"); ctx.eq(#(S.View({ search = "second" })), 1, "still saved")
end)

ct.test("toasts: a library that was replaced is asked again", strict, function(ctx)
    local N, real = ctx.ns.OnScreen, ctx.ns.LTTProvider
    local first = N.Source(); ctx.eq(N.Source(), first, "kept")
    ctx.ns.LTTProvider = function() return nil, "gone" end; ctx.eq(N.Source(), nil, "gone")
    local other = {}; ctx.ns.LTTProvider = function() return { RegisterNotices = function() return other end } end
    ctx.eq(N.Source(), other, "the new one"); ctx.ns.LTTProvider = real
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

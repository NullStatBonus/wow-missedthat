-- Which lines come to the screen as toasts, and when.
local ct = ...
local H = require("toast_helpers")
local start, say, entry, quest = H.start, H.say, H.entry, H.quest
local strict = { failOnError = true }

ct.test("toasts: nothing shows until the player asks, then lines like it do", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "Step 1 done"); ctx.eq(#sent, 0, "off by default")
    S.SetRule(entry(ctx, "Step 1 done"), "like", "toast", true)
    say(ctx, "Step 2 done"); ctx.eq(#sent, 1, "one toast"); ctx.eq(sent[1].title, "Step 2 done", "its text")
    say(ctx, "Another line"); ctx.eq(#sent, 1, "another kind stays quiet")
    ctx.eq(#(S.View({ search = "Step 2" })), 1, "saved once, the toast is not saved again")
    S.SetRule(entry(ctx, "Step 1 done"), "like", "toast", nil); say(ctx, "Step 3 done"); ctx.eq(#sent, 1, "off again")
end)

ct.test("toasts: a written bar stays a bar, and the history keeps the line once", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "first"); S.SetRule(entry(ctx, "first"), "addon", "toast", true)
    -- In a text of the game, two bars are one written bar. LibThatThat puts the title and the detail on the screen as they are.
    for i, text in ipairs({ "a ||cffff0000x", "b ||Hitem:1" }) do
        say(ctx, text); ctx.eq(#sent, i, "a toast"); ctx.eq(sent[i].title, text, "the title is the same text")
        ctx.eq(entry(ctx, text).title, text, "the history has the line as it came")
    end
    ctx.eq(#S.View({ hidden = true }), 3, "the toasts are not saved again")
    local e = S.Add({ addon = entry(ctx, "first").addon, name = "One|Two", method = "chat", title = "c" })
    T.Offer(e); ctx.advance(1); ctx.eq(sent[3].detail, "One||Two", "a sender's name with a bar")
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

ct.test("toasts: a held line that was turned off does not block the next one", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "chosen"); local e = entry(ctx, "chosen"); S.SetRule(e, "like", "toast", true)
    ctx.combat(true); ctx.advance(1); say(ctx, "chosen"); S.SetRule(e, "like", "toast", false); quest(ctx, "Quest 1 done"); ctx.combat(false); ctx.advance(1)
    ctx.eq(#sent, 1, "one"); ctx.eq(sent[1].title, "Quest 1 done", "the one that is still wanted")
end)

ct.test("toasts: the icon of the sender can show, but only when the sender is certain", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "first"); local e = entry(ctx, "first"); S.SetRule(e, "addon", "toast", true)
    ctx.eq(e.sure, "known", "certain")
    say(ctx, "second"); ctx.eq(#sent, 1, "one"); ctx.eq((sent[1].origin or {}).id, "ProbeSender", "its id"); ctx.eq(sent[1].origin.title, e.name, "its name")
    local likely = entry(ctx, "second"); likely.sure = "likely"
    T.Offer(likely); ctx.advance(1); ctx.eq(#sent, 2, "still shows"); ctx.eq(sent[2].origin, nil, "a likely sender is not passed on")
end)

ct.test("toasts: the icon of the sender comes with its mute in the shared notice settings", strict, function(ctx)
    local N = ctx.ns.OnScreen
    local source, why = N.Source(), nil
    local real = source.Send
    local S = start(ctx)
    assert(LibStub("LibThatThat-1.0").RegisterNotices("ProbeSender", { title = "ProbeSender", saved = {} }))
    source.Send = function(n) local ok, reason = real(n); why = reason or "shown"; return ok, reason end
    say(ctx, "first"); S.SetRule(entry(ctx, "first"), "addon", "toast", true)
    say(ctx, "second"); ctx.eq(why, "shown", "not muted")
    ctx.ok(N.Set("addon", "ProbeSender", { muted = true }), "muted by the player")
    say(ctx, "third"); ctx.eq(why, "muted", "kept off the screen"); ctx.eq(#(S.View({ search = "third" })), 1, "still in the history")
end)

ct.test("toasts: a notice without a picture draws the icon of its sender, or that of MissedThat", strict, function(ctx)
    local S, T = start(ctx)
    local lib = LibStub("LibThatThat-1.0")
    assert(lib.RegisterNotices("ProbeSender", { title = "ProbeSender", icon = 134400, saved = {} }))
    say(ctx, "first"); S.SetRule(entry(ctx, "first"), "addon", "toast", true)
    local function drawn(title)
        for _, place in pairs(lib.notices.root.places) do
            for _, row in ipairs(place.rows) do if row:IsShown() and row.notice and row.notice.title == title then return row.icon:IsShown() and row.icon:GetTexture() end end
        end
        error("not drawn: " .. title)
    end
    say(ctx, "second"); ctx.eq(drawn("second"), 134400, "the sender")
    local e = entry(ctx, "first"); e.sure = "likely"; T.Offer(e); ctx.advance(1)
    ctx.eq(drawn("first"), ctx.ns.ICON, "a sender that is not certain")
end)

ct.test("toasts: time on the screen grows with the urgency, and the player can change it", strict, function(ctx)
    local S, T, sent = start(ctx)
    say(ctx, "first"); local e = entry(ctx, "first"); S.SetRule(e, "addon", "toast", true)
    local function seconds(urgency, percent)
        S.SetRule(e, "addon", "urgency", urgency); S.account.noticeTime = percent
        local n = #sent; say(ctx, "second"); ctx.eq(#sent, n + 1, "one toast"); ctx.advance(16)
        return sent[n + 1].duration
    end
    for urgency, want in pairs({ very_low = 3, low = 3.75, normal = 4.5, high = 6, emergency = 7.5 }) do ctx.eq(seconds(urgency), want, urgency) end
    ctx.eq(seconds("normal", 25), 1.125, "shortest"); ctx.eq(seconds("normal", 200), 9, "longest")
    ctx.eq(seconds("emergency", 200), 15, "the most that LibThatThat shows")
    for _, bad in ipairs({ "200", 0, 24, 201, 0 / 0 }) do ctx.eq(seconds("normal", bad), 4.5, "a damaged choice counts as none: " .. tostring(bad)) end
end)

ct.test("toasts: a notice stays on the screen for its time", strict, function(ctx)
    local S, T, sent = start(ctx)
    local ended
    LibStub("LibThatThat-1.0").ObserveNotices("TimeTest", function(event, r) if r.type == "line" and event == "expired" then ended = GetTime() end end)
    say(ctx, "first"); S.SetRule(entry(ctx, "first"), "addon", "toast", true)
    ProbeSender.chat("second")
    for _ = 1, 80 do ctx.advance(0.1) end
    ctx.ok(ended, "gone"); local stayed = ended - sent.first
    ctx.ok(stayed >= 4.5 and stayed < 5.3, "4.5 seconds and the fade: " .. stayed)
end)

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
    source.Send = function(n) sent[#sent + 1] = n; return real(n) end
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
    ctx.ns.OnScreen.Source().Send = function() error("broken") end
    say(ctx, "second"); ctx.eq(#(S.View({ search = "second" })), 1, "still saved")
end)

ct.test("toasts: turned on from the row and from the details", strict, function(ctx)
    local S, T, sent = start(ctx)
    local W = ctx.ns.Window
    say(ctx, "a line"); W.Show(); ctx.advance(0.6)
    local b = W.Parts().list.buttons[1]
    ctx.ok(b.toast.frame:IsShown(), "offered"); b.toast.buttons[1]:Click(); ctx.advance(0.6)
    ctx.eq(S.Rule(entry(ctx, "a line"), "toast"), true, "on"); ctx.ok(b.toast.GetText():find("on", 1, true), b.toast.GetText())
    W.Parts().foot.undo.buttons[1]:Click(); ctx.eq(S.Rule(entry(ctx, "a line"), "toast"), nil, "undone"); ctx.advance(0.6)
    b:Click(); ctx.advance(0.1); W.Parts().rule.toast.buttons[1]:Click(); say(ctx, "from this addon"); ctx.eq(#sent, 1, "for the whole addon")
end)

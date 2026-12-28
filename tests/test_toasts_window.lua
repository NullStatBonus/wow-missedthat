-- Turning toasts on and off in the history window.
local ct = ...
local H = require("toast_helpers")
local start, say, entry, quest = H.start, H.say, H.entry, H.quest
local strict = { failOnError = true }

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

-- Shared by the test_toasts files, which are split by topic so that none needs more than CheckThat's 300 seconds.
local H = require("capture_helpers")

-- What went to the screen, without the samples of the settings page. The pause after an automatic toast is short here,
-- because 5 minutes take the simulator long. realPause keeps the one that players get.
local function start(ctx, realPause)
    H.senders(); ctx.advance(1); ctx.ns.Interest.login = nil; ctx.ns.Store.Clear()
    ctx.ns.Store.account.remind = "never" -- then notices come one by one after a fight. test_moments has the reminder.
    if not realPause then ctx.ns.Toasts.PAUSE = 20 end
    local sent, source = {}, ctx.ns.OnScreen.Source()
    assert(source, "no shared notices")
    local real = source.Send
    source.Send = function(n)
        local ok, why = real(n)
        assert(ok and why == nil, "not shown: " .. tostring(why)); sent[#sent + 1] = n; sent.first = sent.first or GetTime()
        return ok, why
    end
    return ctx.ns.Store, ctx.ns.Toasts, sent
end
local function say(ctx, text) ProbeSender.chat(text); ctx.advance(1) end
local function entry(ctx, text)
    for _, r in ipairs((ctx.ns.Store.View({ hidden = true }))) do if r.entry.title == text then return r.entry end end
    error("not recorded: " .. text)
end

-- The clients give an event a different number of values, and the simulator insists on the right one.
local function fire(ctx, event)
    for n = 0, 20 do
        local args = {}; for i = 1, n do args[i] = 1 end
        if pcall(ctx.fire, event, unpack(args, 1, n)) then return end
    end
    error(event)
end
local function quest(ctx, text) fire(ctx, "QUEST_ACCEPTED"); say(ctx, text) end

return { start = start, say = say, entry = entry, fire = fire, quest = quest }

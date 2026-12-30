-- Who sent a notice.
-- Split by topic, so that no file needs more than CheckThat's 300 seconds.
local ct = ...
local H = require("capture_helpers")
local load, senders, drain, one, healthy = H.load, H.senders, H.drain, H.one, H.healthy

ct.test("sender: direct calls are named", function(ctx)
    senders(); drain(ctx)
    for _, c in ipairs({ { "chat", "chat" }, { "print", "chat" }, { "error", "error" }, { "raid", "raid" }, { "popup", "popup" }, { "timer", "chat" } }) do
        ProbeSender[c[1]]("hello " .. c[1])
        ctx.eq(one(ctx, c[1], c[2], "hello " .. c[1], "ProbeSender").sure, "known", c[1] .. " confidence")
    end
    healthy(ctx)
end)

ct.test("sender: events, deep stacks and tail calls", function(ctx)
    senders(); drain(ctx)
    ProbeSender.onCombat = "combat"; ctx.fire("PLAYER_REGEN_DISABLED")
    one(ctx, "event", "chat", "combat", "ProbeSender")
    ProbeSender.deep("deep", 80); one(ctx, "deep", "chat", "deep", "ProbeSender")
    ProbeSender.tail("tail")
    local log = drain(ctx)
    ctx.eq(#log, 1, "tail entries")
    assert(log[1].addon == nil or log[1].addon == "ProbeSender", "tail call named " .. tostring(log[1].addon))
    healthy(ctx)
end)

ct.test("sender: a library is never named as the sender, and one message is one entry", function(ctx)
    senders(); drain(ctx)
    ProbeSender.ace("ace"); ctx.eq(one(ctx, "ace", "aceconsole", "ace", "ProbeSender").name, "ProbeSender", "name comes from the addon list")
    ProbeSender.acef("acef"); one(ctx, "acef", "aceconsole", "acef", "ProbeSender")
    for _, where in ipairs({ "ChatFrame", "UIErrorsFrame", "RaidWarning", "None" }) do
        ProbeSender.sink("sink " .. where, where); one(ctx, "sink " .. where, "libsink", "sink " .. where, "ProbeSender")
    end
    healthy(ctx)
end)

ct.test("sender: toasts, including repeats and queued ones", function(ctx)
    senders(); drain(ctx)
    ProbeSender.toast("t1"); one(ctx, "toast", "libtoast", "t1", "ProbeSender")
    ProbeSender.toast("t1"); one(ctx, "same toast again", "libtoast", "t1", "ProbeSender")
    load("ProbeOther"); ProbeOther.embed(); drain(ctx)
    ProbeOther.empty(); ctx.eq(#drain(ctx), 0, "empty toast")
    local want = {}
    for i = 1, 14 do
        local who = i % 3 == 0 and "ProbeOther" or "ProbeSender"
        _G[who].toast("q" .. i); want["q" .. i] = who
    end
    local seen = {}
    for _ = 1, 20 do
        -- the simulator does not finish the toast's fade, so close the oldest toast by its own button
        local oldest = LibStub("LibToast-1.0").active_toasts[1]
        if oldest then oldest.dismiss_button:Click() end
        for _, e in ipairs(drain(ctx)) do -- this also waits for the next toast
            local text = e.detail or e.title
            ctx.eq(e.count, 1, "queued toast recorded once")
            ctx.eq(seen[text], nil, text .. " seen twice"); seen[text] = e.addon or "unknown"
        end
    end
    for text, who in pairs(want) do ctx.eq(seen[text], who, text .. " sender") end
    for text in pairs(seen) do assert(want[text], "unexpected " .. text) end
    healthy(ctx)
end)

ct.test("sender: a queued toast's name is not given to the next toast", function(ctx)
    senders(); load("ProbeOther"); ProbeOther.embed(); drain(ctx)
    for i = 1, 10 do ProbeSender.toast("fill" .. i) end
    ProbeSender.toast("queued"); ProbeSender.sink("sunk", "LibToast-1.0"); drain(ctx)
    local toasts = LibStub("LibToast-1.0")
    for _ = 1, 14 do if toasts.active_toasts[1] then toasts.active_toasts[1].dismiss_button:Click() end end
    drain(ctx)
    ProbeOther.toast("fresh")
    local e = drain(ctx)[1]
    ctx.eq(e.detail or e.title, "fresh", "recorded"); ctx.ok(e.addon ~= "ProbeSender", "not credited to the queued sender")
    healthy(ctx)
end)

ct.test("sender: a sink owned by another addon does not take the credit", function(ctx)
    senders(); load("ProbeOther"); ProbeOther.embed(); drain(ctx)
    ProbeSender.sink("mine", "OtherSink")
    local log = drain(ctx)
    ctx.eq(#log, 2, "the notice and the sink's own line")
    local by = {}
    for _, e in ipairs(log) do by[e.title] = e end
    ctx.eq(by["mine"].addon, "ProbeSender", "notice sender"); ctx.eq(by["mine"].method, "libsink", "notice method")
    ProbeSender.sink("one", "OtherSink") -- the sink's own line ends in the same word
    by = {}
    for _, e in ipairs(drain(ctx)) do by[e.title] = e end
    ctx.eq(by["one"].method, "libsink", "short notice")
    ctx.eq(by["Other counted one"].addon, "ProbeOther", "own line sender")
    healthy(ctx)
end)

ct.test("chat skins: a wrapper is not named as the sender", function(ctx)
    senders(); drain(ctx)
    load("ProbeChatSkin")
    ProbeSender.chat("skinned")
    local log = drain(ctx)
    ctx.eq(#log, 1, "entries")
    ctx.eq(log[1].addon, "ProbeSender", "sender")
    -- replaced again without any event: the first line may be unnamed, never wrongly named
    local old = DEFAULT_CHAT_FRAME.AddMessage
    DEFAULT_CHAT_FRAME.AddMessage = function(self, ...) return (old(self, ...)) end
    ProbeSender.chat("late wrapper")
    log = drain(ctx)
    ctx.eq(#log, 1, "late entries")
    assert(log[1].addon == nil or log[1].addon == "ProbeSender", "late wrapper named " .. tostring(log[1].addon))
    DEFAULT_CHAT_FRAME.AddMessage = old -- the wrapper is taken out again
    ctx.ns.Capture.Scan()
    ProbeSender.chat("restored"); one(ctx, "restored", "chat", "restored", "ProbeSender")
    healthy(ctx)
end)

ct.test("sender: an addon that closes a toast is not credited with the next one", function(ctx)
    senders(); load("ProbeOther"); ProbeOther.embed(); drain(ctx)
    local toasts, n = LibStub("LibToast-1.0"), 0
    repeat n = n + 1; ProbeSender.toast("fill" .. n) until #toasts.queued_toasts > 0
    drain(ctx)
    local real = debugstack
    debugstack = function(...) return "[Interface/AddOns/ProbeOther/Other.lua]:1: in function <x>\n" .. real(...) end
    toasts.active_toasts[1].dismiss_button:Click()
    local log = drain(ctx)
    for _ = 1, 5 do if #log == 0 then ctx.advance(1); log = drain(ctx) end end
    debugstack = real
    ctx.eq(#log, 1, "the waiting toast came"); ctx.eq(log[1].detail, "fill" .. n, "its text")
    ctx.eq(log[1].addon, nil, "in doubt, so no name")
end)

ct.test("sender: another addon that only listens too does not hide the sender", function(ctx)
    senders(); drain(ctx)
    -- In the game a function that was only hooked stays secure (measured on Forever, #1). The simulator says otherwise for frames.
    local listened, hookIt, isSecure = {}, hooksecurefunc, issecurevariable
    hooksecurefunc = function(t, k, fn) hookIt(t, k, fn); listened[t[k]] = true end
    issecurevariable = function(t, k) return type(t) == "table" and listened[t[k]] or isSecure(t, k) end
    for _, hook in ipairs({ { DEFAULT_CHAT_FRAME, "AddMessage" }, { UIErrorsFrame, "AddMessage" }, { _G, "RaidNotice_AddMessage" }, { _G, "StaticPopup_Show" } }) do
        hooksecurefunc(hook[1], hook[2], function() end)
    end
    for _, c in ipairs({ { "chat", "chat" }, { "error", "error" }, { "raid", "raid" }, { "popup", "popup" } }) do
        ProbeSender[c[1]]("hello " .. c[1]); one(ctx, c[1], c[2], "hello " .. c[1], "ProbeSender")
    end
end)

ct.test("sender: an addon that replaces the function is still not taken for the sender", function(ctx)
    senders(); drain(ctx)
    local real = DEFAULT_CHAT_FRAME.AddMessage
    local wrapper = assert(loadstring("local real = ... return function(...) return real(...) end", "@Interface/AddOns/Wrapper/Wrapper.lua"))(real)
    DEFAULT_CHAT_FRAME.AddMessage = wrapper
    ProbeSender.chat("wrapped"); local e = drain(ctx)[1]
    ctx.ok(e.addon ~= "Wrapper", "not the wrapper")
end)

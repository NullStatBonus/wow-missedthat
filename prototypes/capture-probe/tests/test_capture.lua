local ct = ...
-- Each test asks one of the questions in issue #1.

local function P() return MissedThatProbe end
local function load(name) local ok, why = C_AddOns.LoadAddOn(name); assert(ok, name .. ": " .. tostring(why)) end
local function senders() load("ProbeSender"); ProbeSender.embed() end
local function drain(ctx) ctx.advance(0.5); local out = P().log; P().log = {}; return out end
local function one(ctx, what, method, text, sender)
    local log = drain(ctx)
    ctx.eq(#log, 1, what .. ": entries")
    ctx.eq(log[1].method, method, what .. ": method")
    ctx.eq(log[1].text, text, what .. ": text")
    ctx.eq(log[1].sender, sender, what .. ": sender")
    return log[1]
end
local function healthy(ctx) ctx.eq(P().errors, 0, "probe errors " .. tostring(P().lastError)) end

ct.test("sender: direct calls are named", function(ctx)
    senders(); drain(ctx)
    for _, c in ipairs({ { "chat", "chat" }, { "print", "chat" }, { "error", "error" }, { "raid", "raid" }, { "popup", "popup" }, { "timer", "chat" } }) do
        ProbeSender[c[1]]("hello " .. c[1])
        ctx.eq(one(ctx, c[1], c[2], "hello " .. c[1], "ProbeSender").confidence, "known", c[1] .. " confidence")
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
    assert(log[1].sender == nil or log[1].sender == "ProbeSender", "tail call named " .. tostring(log[1].sender))
    healthy(ctx)
end)

ct.test("sender: a library is never named as the sender, and one message is one entry", function(ctx)
    senders(); drain(ctx)
    ProbeSender.ace("ace"); ctx.eq(one(ctx, "ace", "aceconsole", "ace", "ProbeSender").name, "Probe Sender", "ace name")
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
        ctx.advance(1)
        for _, e in ipairs(P().log) do
            ctx.eq(seen[e.text], nil, e.text .. " seen twice"); seen[e.text] = e.sender or "unknown"
        end
        P().log = {}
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
    ProbeOther.toast("fresh"); one(ctx, "fresh", "libtoast", "fresh", "ProbeOther")
    healthy(ctx)
end)

ct.test("sender: a sink owned by another addon does not take the credit", function(ctx)
    senders(); load("ProbeOther"); ProbeOther.embed(); drain(ctx)
    ProbeSender.sink("mine", "OtherSink")
    local log = drain(ctx)
    ctx.eq(#log, 2, "the notice and the sink's own line")
    local by = {}
    for _, e in ipairs(log) do by[e.text] = e end
    ctx.eq(by["mine"].sender, "ProbeSender", "notice sender"); ctx.eq(by["mine"].method, "libsink", "notice method")
    ProbeSender.sink("one", "OtherSink") -- the sink's own line ends in the same word
    ctx.eq(#drain(ctx), 2, "short notice and the sink's own line")
    ctx.eq(by["Other counted one"].sender, "ProbeOther", "own line sender")
    healthy(ctx)
end)

ct.test("chat skins: a wrapper is not named as the sender", function(ctx)
    senders(); drain(ctx)
    load("ProbeChatSkin")
    ProbeSender.chat("skinned")
    local log = drain(ctx)
    ctx.eq(#log, 1, "entries")
    ctx.eq(log[1].sender, "ProbeSender", "sender")
    -- replaced again without any event: the first line may be unnamed, never wrongly named
    local old = DEFAULT_CHAT_FRAME.AddMessage
    DEFAULT_CHAT_FRAME.AddMessage = function(self, ...) return (old(self, ...)) end
    ProbeSender.chat("late wrapper")
    log = drain(ctx)
    ctx.eq(#log, 1, "late entries")
    assert(log[1].sender == nil or log[1].sender == "ProbeSender", "late wrapper named " .. tostring(log[1].sender))
    DEFAULT_CHAT_FRAME.AddMessage = old -- the wrapper is taken out again
    P().Scan()
    ProbeSender.chat("restored"); one(ctx, "restored", "chat", "restored", "ProbeSender")
    healthy(ctx)
end)

ct.test("late: libraries that load after the probe", { optionalDeps = false }, function(ctx)
    ctx.eq(LibStub and LibStub("LibSink-2.0", true), nil, "no library yet")
    load("ProbeHostLate"); senders(); drain(ctx)
    ProbeSender.ace("ace"); one(ctx, "ace", "aceconsole", "ace", "ProbeSender")
    ProbeSender.sink("sink", "ChatFrame"); one(ctx, "sink", "libsink", "sink", "ProbeSender")
    ProbeSender.toast("toast"); one(ctx, "toast", "libtoast", "toast", "ProbeSender")
    healthy(ctx)
end)

ct.test("late: a newer library version replaces the hooked functions", function(ctx)
    senders(); load("ProbeUpgrade"); drain(ctx)
    ProbeSender.ace("ace"); one(ctx, "ace", "aceconsole", "ace", "ProbeSender")
    ProbeSender.sink("sink", "UIErrorsFrame"); one(ctx, "sink", "libsink", "sink", "ProbeSender")
    ProbeSender.toast("toast"); one(ctx, "toast", "libtoast", "toast", "ProbeSender")
    healthy(ctx)
end)

ct.test("late: a sink registered later is seen", function(ctx)
    senders(); drain(ctx)
    local got
    LibStub("LibSink-2.0"):RegisterSink("Extra", "Extra", "Extra", function(_, text) got = text end)
    ProbeSender.sink("extra", "Extra")
    ctx.eq(got, "extra", "source still works")
    one(ctx, "extra", "libsink", "extra", "ProbeSender")
    healthy(ctx)
end)

ct.test("privacy: player chat and whispers are not kept", function(ctx)
    senders(); drain(ctx)
    local id = 100
    for _, d in ipairs({ "WHISPER", "SAY", "YELL", "EMOTE" }) do
        id = id + 1
        ctx.state({ incomingChat = { distribution = d, name = "Scout", guid = "Player-1-2", lineID = id, text = "private" .. d } })
        ctx.eq(#drain(ctx), 0, d .. " entries")
    end
    ProbeSender.echo = true
    ctx.state({ incomingChat = { distribution = "WHISPER", name = "Scout", guid = "Player-1-2", lineID = 200, text = "echoed" } })
    ctx.eq(#drain(ctx), 0, "whisper repeated by an addon")
    ProbeSender.echo = "error"
    ctx.state({ incomingChat = { distribution = "WHISPER", name = "Scout", guid = "Player-1-2", lineID = 201, text = "echoed" } })
    ctx.eq(#drain(ctx), 0, "whisper repeated as error text")
    ctx.eq(ProbeSender.echoed, 2, "the addon did repeat both")
    DEFAULT_CHAT_FRAME:AddMessage("Scout: drawn by a chat addon", 1, 1, 1, 7)
    ctx.eq(#drain(ctx), 0, "line with a chat type id")
    DEFAULT_CHAT_FRAME:AddMessage("|Hplayer:Scout|h[Scout]|h: old line")
    ctx.eq(#drain(ctx), 0, "redrawn player line")
    healthy(ctx)
end)

ct.test("protected: every hook drops protected text without touching it", { clients = { "forever" } }, function(ctx)
    senders(); drain(ctx)
    local secret = secretwrap("private")
    ctx.eq(issecretvalue(secret), true, "text is protected")
    local function protectedCount() local n = 0; for _, d in pairs(P().dropped) do n = n + (d.protected or 0) end return n end
    local cases = { chat = { "chat" }, error = { "error" }, raid = { "raid" }, popup = { "popup" }, ace = { "ace" }, toast = { "toast" },
        sinkError = { "sink", "UIErrorsFrame" }, sinkNone = { "sink", "None" } }
    local reached = {}
    for name, c in pairs(cases) do
        local before = protectedCount()
        local shown = pcall(ProbeSender[c[1]], secret, c[2])
        ctx.eq(#drain(ctx), 0, name .. " entries")
        if shown then assert(protectedCount() > before, name .. " never reached a hook"); reached[#reached + 1] = name end
    end
    -- the simulator refuses protected text in LibSink and pop-ups before any hook; only the game can show those two
    table.sort(reached)
    ctx.eq(table.concat(reached, " "), "ace chat error raid toast", "sources that accepted protected text")
    healthy(ctx)
end)

ct.test("isolation: our errors never reach the source, and each source turns off alone", function(ctx)
    senders(); drain(ctx)
    P().off.error = true
    ProbeSender.error("off"); ctx.eq(#drain(ctx), 0, "off source")
    ProbeSender.chat("on"); one(ctx, "other source", "chat", "on", "ProbeSender")
    local real = debugstack
    debugstack = function() error("boom") end
    local ok = pcall(ProbeSender.chat, "x")
    debugstack = real
    ctx.eq(ok, true, "source did not see the error")
    ctx.eq(P().lastError, "unknown place", "error text is not kept")
    ctx.eq(P().errors, 1, "error counted")
end)

ct.test("report: the in-game commands work", function(ctx)
    ctx.slash("/mtprobe test"); ctx.advance(2)
    for _, k in ipairs({ "chat", "print", "error", "raid", "popup", "timer", "deep", "ace", "sink", "toast" }) do
        ctx.eq(MissedThatProbeDB.selfTest[k], "right", k)
    end
    ctx.slash("/mtprobe cost"); ctx.slash("/mtprobe report")
    ctx.eq(MissedThatProbeDB.errors, 0, "errors")
    local function noText(t) for k, v in pairs(t) do
        if type(v) == "table" then noText(v) end
        assert(not tostring(k):find("probe %a") and not tostring(v):find("probe %a"), "message text saved") end end
    noText(MissedThatProbeDB)
end)

ct.test("taint: hooked names stay secure", function(ctx)
    senders()
    -- Only the global can be checked here: the simulator reads every method of a chat frame as insecure, also on frames
    -- without a hook. /mtprobe report reads the frame methods in the game.
    ctx.eq((issecurevariable("StaticPopup_Show")), true, "StaticPopup_Show")
end)

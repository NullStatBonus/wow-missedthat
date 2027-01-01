-- What must never be kept, and errors that must never reach another addon.
-- Split by topic, so that no file needs more than CheckThat's 300 seconds.
local ct = ...
local H = require("capture_helpers")
local load, senders, drain, one, healthy = H.load, H.senders, H.drain, H.one, H.healthy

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

ct.test("privacy: every kind of player link keeps a line out, whatever shows it", function(ctx)
    senders(); drain(ctx)
    local links = { player = "|Hplayer:Scout|h[Scout]|h", BNplayer = "|HBNplayer:x:1|h[x]|h", channel = "|Hchannel:channel:2|h[2. Trade]|h",
        community = "|HplayerCommunity:Scout:1:2|h[Scout]|h", GM = "|HplayerGM:Scout|h[Scout]|h", protectedName = "|Kq1|k" }
    for name, link in pairs(links) do
        for _, place in ipairs({ "chat", "error", "raid", "popup" }) do
            ProbeSender[place](link .. " private"); ctx.eq(#drain(ctx), 0, name .. " in " .. place)
        end
    end
    ProbeSender.chat("|Hitem:1::|h[Cloth]|h arrived"); ctx.eq(#drain(ctx), 1, "another link is kept") -- so the lines above stay out for their link
    healthy(ctx)
end)

ct.test("protected: no source keeps protected text", { clients = { "forever" } }, function(ctx)
    senders(); drain(ctx)
    local secret = secretwrap("private")
    ctx.eq(issecretvalue(secret), true, "text is protected")
    local cases = { chat = { "chat" }, error = { "error" }, raid = { "raid" }, popup = { "popup" }, ace = { "ace" }, toast = { "toast" },
        sinkError = { "sink", "UIErrorsFrame" }, sinkNone = { "sink", "None" } }
    local shown = {}
    for name, c in pairs(cases) do
        if pcall(ProbeSender[c[1]], secret, c[2]) then shown[#shown + 1] = name end
        ctx.eq(#drain(ctx), 0, name .. " entries")
    end
    table.sort(shown)
    ctx.eq(table.concat(shown, " "), "ace chat error popup raid sinkError sinkNone toast", "sources that showed protected text")
    healthy(ctx)
end)

ct.test("isolation: our errors never reach the source", function(ctx)
    senders(); drain(ctx)
    local real = debugstack
    debugstack = function() error("boom") end
    local ok = pcall(ProbeSender.chat, "x")
    debugstack = real
    ctx.eq(ok, true, "the source did not see the error")
    ctx.eq(ctx.ns.Capture.errors, 1, "counted"); ctx.ok(not ctx.ns.Capture.lastError:find("boom"), "its words are not kept")
end)

ct.test("isolation: a method that removes itself, and a failing addon list", function(ctx)
    senders(); drain(ctx)
    local t = setmetatable({}, { __index = function() error("gone") end })
    rawset(t, "Show", function(self) rawset(self, "Show", nil) end)
    ctx.ns.Capture.Attach(t, "Show", function() end)
    ctx.eq(pcall(t.Show, t), true, "the caller saw no error")
    local real = C_AddOns.GetAddOnInfo
    C_AddOns.GetAddOnInfo = function() error("no list") end
    ProbeSender.chat("kept"); local e = one(ctx, "kept", "chat", "kept", "ProbeSender")
    C_AddOns.GetAddOnInfo = real
    ctx.eq(e.name, "ProbeSender", "the folder is the name")
end)

ct.test("isolation: one broken source does not stop the others", function(ctx)
    LibStub("LibSink-2.0").handlers = 5
    ctx.ns.Capture.Scan()
    load("ProbeSender"); LibStub("AceConsole-3.0"):Embed(ProbeSender.obj); drain(ctx)
    ProbeSender.ace("ace"); one(ctx, "ace", "aceconsole", "ace", "ProbeSender")
    ProbeSender.chat("chat"); one(ctx, "chat", "chat", "chat", "ProbeSender")
end)

ct.test("privacy: a whisper's words are never searched, also when chat comes in two frames in a row", function(ctx)
    senders(); drain(ctx)
    local find, searched = string.find, false
    -- The simulator's own drawing code searches the text too. Only a call that MissedThat takes part in counts.
    string.find = function(s, ...)
        if s == "Scout said echoed" and find(debugstack(2, 100, 100), "AddOns/MissedThat/", 1, true) then searched = true end
        return find(s, ...)
    end
    assert(loadstring('local at = ("Scout said echoed"):find("echoed") return at', "@Interface/AddOns/MissedThat/Control.lua"))()
    ctx.eq(searched, true, "a search by MissedThat is noticed"); searched = false
    ProbeSender.echo = true
    local after, held = C_Timer.After, {}
    C_Timer.After = function(_, fn) held[#held + 1] = fn end
    for id = 300, 301 do
        ctx.advance(0.1)
        ctx.state({ incomingChat = { distribution = "WHISPER", name = "Scout", guid = "Player-1-2", lineID = id, text = "echoed" } })
    end
    C_Timer.After = after
    for _, fn in ipairs(held) do fn() end
    local log = drain(ctx)
    string.find = find
    ctx.ok(ProbeSender.echoed >= 2, "the addon repeated them"); ctx.eq(#log, 0, "nothing kept"); ctx.eq(searched, false, "never searched")
end)

ct.test("privacy: a whisper that waits in the toast queue is not kept", function(ctx)
    senders(); drain(ctx)
    for i = 1, 10 do ProbeSender.toast("fill" .. i) end
    drain(ctx)
    local f = CreateFrame("Frame")
    f:RegisterEvent("CHAT_MSG_WHISPER")
    f:SetScript("OnEvent", function(_, _, msg) ProbeSender.toast("heard " .. msg) end)
    ctx.state({ incomingChat = { distribution = "WHISPER", name = "Scout", guid = "Player-1-2", lineID = 400, text = "private" } })
    f:UnregisterAllEvents(); ctx.advance(0.1); ProbeSender.toast("mine")
    local toasts, shown = LibStub("LibToast-1.0"), {}
    for _ = 1, 16 do
        if toasts.active_toasts[1] then toasts.active_toasts[1].dismiss_button:Click() end
        for _, e in ipairs(drain(ctx)) do shown[e.detail or e.title] = e.addon or "unknown" end
    end
    ctx.eq(shown["heard private"], nil, "the whisper"); ctx.eq(shown["mine"], "ProbeSender", "the next toast is kept")
    healthy(ctx)
end)

ct.test("taint: hooked names stay secure", function(ctx)
    senders()
    -- Only the global can be checked here: the simulator reads every method of a chat frame as insecure, also on frames
    -- without a hook. The prototype showed in the game that they stay secure (issue #1).
    ctx.eq((issecurevariable("StaticPopup_Show")), true, "StaticPopup_Show")
end)

ct.test("privacy: a queued whisper that shows before the next flush is not kept", function(ctx)
    senders(); load("ProbeOther"); ProbeOther.embed(); drain(ctx)
    local toasts, n = LibStub("LibToast-1.0"), 0
    repeat n = n + 1; ProbeSender.toast("fill" .. n) until #toasts.queued_toasts > 0
    toasts.active_toasts[1].dismiss_button:Click(); drain(ctx)
    local after, held = C_Timer.After, {}
    C_Timer.After = function(_, fn) held[#held + 1] = fn end
    local f = CreateFrame("Frame")
    f:RegisterEvent("CHAT_MSG_WHISPER")
    f:SetScript("OnEvent", function(_, _, msg) ProbeSender.toast("heard " .. msg) end)
    ctx.state({ incomingChat = { distribution = "WHISPER", name = "Scout", guid = "Player-1-2", lineID = 500, text = "private" } })
    f:UnregisterAllEvents()
    ctx.ok(#toasts.queued_toasts > 0, "the whisper waits")
    for _ = 1, 30 do
        if #toasts.queued_toasts == 0 then break end
        ctx.advance(0.2)
        if toasts.active_toasts[1] then toasts.active_toasts[1].dismiss_button:Click() end
    end
    ctx.eq(#toasts.queued_toasts, 0, "the whisper was shown before the flush")
    C_Timer.After = after
    for _, fn in ipairs(held) do fn() end
    for _, e in ipairs(drain(ctx)) do ctx.ok(not (e.detail or e.title):find("private"), "kept " .. (e.detail or e.title)) end
    healthy(ctx)
end)

ct.test("privacy: chat later in a frame also covers what came before it", function(ctx)
    senders(); drain(ctx)
    ProbeSender.chat("frame one")
    local after, held = C_Timer.After, {}
    ctx.advance(0.1); drain(ctx)
    C_Timer.After = function(_, fn) held[#held + 1] = fn end
    ProbeSender.chat("over"); ctx.advance(0.1); ProbeSender.chat("before the whisper")
    C_Timer.After = after
    for _, fn in ipairs(held) do fn() end -- the flush runs in the middle of the second frame
    ctx.state({ incomingChat = { distribution = "WHISPER", name = "Scout", guid = "Player-1-2", lineID = 600, text = "x" } })
    one(ctx, "only the finished frame", "chat", "over", "ProbeSender")
end)

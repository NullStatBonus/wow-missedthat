local ct = ...
-- The senders are invented addons from prototypes/capture-probe. The libraries are the real ones.

local function load(name) local ok, why = C_AddOns.LoadAddOn(name); assert(ok, name .. ": " .. tostring(why)) end
local function senders() load("ProbeSender"); ProbeSender.embed() end
-- What was recorded since the last call, oldest first.
local function drain(ctx)
    ctx.advance(0.5)
    local S, out = ctx.ns.Store, {}
    for _, row in ipairs((S.View({ hidden = true }))) do table.insert(out, 1, row.entry) end
    S.Clear()
    return out
end
local function one(ctx, what, method, text, sender)
    local log = drain(ctx)
    ctx.eq(#log, 1, what .. ": entries")
    ctx.eq(log[1].method, method, what .. ": method")
    ctx.eq(log[1].detail or log[1].title, text, what .. ": text")
    ctx.eq(log[1].addon, sender, what .. ": sender")
    ctx.eq(log[1].count, 1, what .. ": recorded once")
    return log[1]
end
local function healthy(ctx) ctx.eq(ctx.ns.Capture.errors, 0, "errors " .. tostring(ctx.ns.Capture.lastError)) end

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
        ctx.advance(1)
        for _, e in ipairs(drain(ctx)) do
            local text = e.detail or e.title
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
    -- The simulator refuses protected text in LibSink before any hook, and in pop-ups below level 10. Only the game can show those two for sure.
    table.sort(shown)
    ctx.eq((table.concat(shown, " "):gsub("popup ", "")), "ace chat error raid toast", "sources that showed protected text")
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

ct.test("each source turns off alone, and stays off after a reload", function(ctx)
    local calls = { chat = { "chat" }, error = { "error" }, raid = { "raid" }, popup = { "popup" }, aceconsole = { "ace" },
        libsink = { "sink", "ChatFrame" }, libtoast = { "toast" } }
    senders(); drain(ctx)
    for off in pairs(calls) do
        MissedThatDB.off[off] = true
        for method, c in pairs(calls) do
            ProbeSender[c[1]]("text " .. method .. off, c[2])
            local log = drain(ctx)
            ctx.eq(#log, method == off and 0 or 1, method .. " while " .. off .. " is off")
            ctx.eq(log[1] and log[1].method, method ~= off and method or nil, method .. " is recorded as itself")
        end
        MissedThatDB.off[off] = nil
    end
    MissedThatDB.off.chat = true
    ctx.reload(); senders(); drain(ctx)
    ProbeSender.chat("still off"); ctx.eq(#drain(ctx), 0, "after a reload")
end)

ct.test("a typed command's text is a reply, and hidden", function(ctx)
    senders(); drain(ctx)
    local real = debugstack
    -- The simulator has no edit box on the stack. This is its line in the game.
    debugstack = function(...) return real(...) .. "\n[Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua]:259: in function 'ParseText'" end
    for _, c in ipairs({ { "print", "chat" }, { "ace", "aceconsole" }, { "sink", "libsink" } }) do
        ProbeSender[c[1]]("typed " .. c[1], "ChatFrame")
        ctx.eq(one(ctx, c[1], c[2], "typed " .. c[1], "ProbeSender").type, "reply", c[1] .. " type")
    end
    ProbeSender.popup("Sure?"); ctx.eq(one(ctx, "popup", "popup", "Sure?", "ProbeSender").type, "question", "a question stays a question")
    ProbeSender.error("Failed"); ctx.eq(one(ctx, "error", "error", "Failed", "ProbeSender").type, "event", "error text is not a reply")
    ProbeSender.print("hidden"); ctx.advance(1); ctx.eq(#(ctx.ns.Store.View()), 0, "hidden from the list")
    debugstack = real
    ctx.ns.Store.Clear()
    ProbeSender.print("later"); ctx.eq(one(ctx, "later", "chat", "later", "ProbeSender").type, "event", "not typed")
end)

ct.test("one line in two chat windows is one notice, and two lines are two", function(ctx)
    senders(); drain(ctx)
    ctx.ok(ChatFrame3 and ChatFrame3 ~= DEFAULT_CHAT_FRAME, "a second window")
    DEFAULT_CHAT_FRAME:AddMessage("everywhere"); ChatFrame3:AddMessage("everywhere")
    local log = drain(ctx)
    ctx.eq(#log, 1, "one entry"); ctx.eq(log[1].count, 1, "one notice")
    ProbeSender.chat("twice"); ProbeSender.chat("twice")
    ctx.eq(drain(ctx)[1].count, 2, "really sent twice")
    DEFAULT_CHAT_FRAME:AddMessage("again"); ChatFrame3:AddMessage("again"); ChatFrame3:AddMessage("again")
    ctx.eq(drain(ctx)[1].count, 2, "twice in the second window")
end)

ct.test("the combat log window is not watched", function(ctx)
    senders(); drain(ctx)
    ChatFrame2:AddMessage("You hit for 5"); ctx.eq(#drain(ctx), 0, "nothing kept")
end)

ct.test("MissedThat is an output that LibSink offers", function(ctx)
    senders(); drain(ctx)
    ctx.ok(LibStub("LibSink-2.0").handlers.MissedThat, "registered")
    local before, other = #ctx.said(), 0
    CombatText_AddMessage = function() other = other + 1 end
    ProbeSender.sink("kept only here", "MissedThat")
    one(ctx, "output", "libsink", "kept only here", "ProbeSender")
    ctx.eq(#ctx.said(), before, "shown nowhere else"); ctx.eq(other, 0, "no other output was used")
    healthy(ctx)
end)

ct.test("text sent before the history has loaded is not lost", function(ctx)
    load("ProbeSender")
    local S = ctx.ns.Store
    local add, tries = S.Add, 0
    S.Add = function(...) tries = tries + 1; return add(...) end
    ProbeSender.chat("early"); ctx.eq(tries, 0, "not saved in the same frame, when the history may not have loaded")
    S.Load()
    one(ctx, "early", "chat", "early", "ProbeSender")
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

ct.test("LibSink's default output is recorded once", function(ctx)
    senders(); drain(ctx)
    CombatText_AddMessage = CombatText_AddMessage or function() end -- the game loads this with its combat text
    ProbeSender.sink("default", nil); one(ctx, "default", "libsink", "default", "ProbeSender")
    ProbeSender.store.sink20OutputSink = "ChatFrame"
    LibStub("LibSink-2.0"):Pour(ProbeSender.obj, "through the library", 1, 1, 1)
    one(ctx, "library", "libsink", "through the library", nil) -- this file called it, so the sender is unknown
    healthy(ctx)
end)

ct.test("turning LibSink off leaves a sink's own lines alone", function(ctx)
    senders(); load("ProbeOther"); ProbeOther.embed(); drain(ctx)
    ctx.ns.Store.off.libsink = true
    ProbeSender.sink("mine", "OtherSink")
    local e = one(ctx, "own line", "chat", "Other counted one", "ProbeOther")
    ctx.eq(e.type, "event", "type")
end)

ct.test("the game's own answer to a typed command is not recorded", function(ctx)
    local at = "[Interface/AddOns/Blizzard_ChatFrameBase/Shared/"
    local typed = at .. "ChatFrameEditBox.lua]:259: in function 'ParseText'"
    local game = "[Interface/AddOns/Blizzard_ChatFrameBase/Shared/SlashCommands.lua]:12: in function <x>\n"
    ctx.eq(ctx.ns.FindSender(game .. typed).kind, "game", "game command")
    local run = ctx.ns.FindSender('[string "print(1)"]:1: in main chunk\n' .. game .. typed)
    ctx.eq(run.kind, "unknown", "/run"); ctx.eq(run.typed, true, "/run is typed")
    ctx.eq(ctx.ns.FindSender("(tail call): ?\n" .. typed).kind, "unknown", "a handler that is hidden by a tail call")
    ctx.eq(ctx.ns.FindSender(at .. "ChatFrame.lua]:9: in function 'MessageEventHandler'").kind, "chat", "player chat")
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

ct.test("addon objects are not asked for their text again", function(ctx)
    senders(); drain(ctx)
    local asked = 0
    local object = setmetatable({}, { __tostring = function() asked = asked + 1; return "seen" .. asked end })
    ProbeSender.ace(object)
    local shown = asked
    local log = drain(ctx)
    ctx.eq(asked, shown, "only the library asked"); ctx.eq(#log, 1, "one entry")
    ctx.ok(log[1].title:find("seen" .. shown), "the text that was shown")
    getmetatable(ProbeSender.obj).__tostring = function() asked = asked + 1; return "Probe Sender" end
    asked = 0; ProbeSender.sink("x", "None"); drain(ctx)
    ctx.eq(asked, 0, "a sink message does not ask for a name")
    healthy(ctx)
end)

ct.test("colored text through a colored output is one notice", function(ctx)
    senders(); drain(ctx)
    for _, where in ipairs({ "RaidWarning", "ChatFrame", "UIErrorsFrame" }) do
        ProbeSender.sink("|cffff0000red|r", where); one(ctx, where, "libsink", "|cffff0000red|r", "ProbeSender")
    end
end)

ct.test("AceConsole lines for the combat log are not recorded", function(ctx)
    senders(); drain(ctx)
    ProbeSender.obj:Print(ChatFrame2, "combat only"); ProbeSender.obj:Printf(ChatFrame2, "%s", "combat only")
    ctx.eq(#drain(ctx), 0, "nothing kept")
    ProbeSender.obj:Print(ChatFrame3, "third window", 5, nil, true)
    ctx.eq(drain(ctx)[1].title, "third window 5 nil true", "another window, plain values")
end)

ct.test("an event line does not vanish into a reply with the same words", function(ctx)
    senders(); drain(ctx)
    local real = debugstack
    local line = "[Interface/AddOns/ProbeSender/Sender.lua]:7: in function <x>"
    debugstack = function() return line .. "\n[Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua]:259: in function 'ParseText'" end
    DEFAULT_CHAT_FRAME:AddMessage("Ready")
    debugstack = function() return line end
    ChatFrame3:AddMessage("Ready")
    debugstack = real
    ctx.eq(#drain(ctx), 2, "a reply and an event")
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

ct.test("AceConsole: exact numbers, objects and windows", function(ctx)
    senders(); drain(ctx)
    ProbeSender.obj:Printf("%.16f", 1 / 3); one(ctx, "number", "aceconsole", ("%.16f"):format(1 / 3), nil) -- called from this file
    local looked = 0
    local odd = setmetatable({}, { __index = function() looked = looked + 1 end, __tostring = function() return "Ready" end })
    ProbeSender.obj:Print(odd)
    ctx.eq(looked, 1, "only the library asked the object")
    ProbeSender.obj:Print("Ready")
    ctx.eq(#drain(ctx), 2, "the object's line and the plain line"); ctx.eq(looked, 1, "nor later")
    ctx.ns.Store.off.aceconsole = true
    ProbeSender.obj:Print(odd); ctx.eq(#drain(ctx), 0, "an object's line while AceConsole is off")
    ctx.ns.Store.off.aceconsole = nil
    local own = { AddMessage = function(_, text) end }
    ProbeSender.obj:Print(own, "to its own window"); ctx.eq(drain(ctx)[1].title, "to its own window", "an addon's own window")
    ProbeSender.obj:Print(ChatFrame1, "both"); ProbeSender.obj:Print(ChatFrame3, "both")
    ctx.eq(drain(ctx)[1].count, 1, "one line in two windows")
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

ct.test("an output that puts a label in front is still one notice", function(ctx)
    senders(); drain(ctx)
    LibStub("LibSink-2.0"):RegisterSink("Label", "Label", "Label", function(_, text) DEFAULT_CHAT_FRAME:AddMessage("[Alert] " .. text) end)
    ProbeSender.sink("Ready", "Label"); one(ctx, "label", "libsink", "Ready", "ProbeSender")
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

ct.test("AceConsole: an addon's own Print is one chat line, not two", function(ctx)
    senders(); drain(ctx)
    local obj = LibStub("AceConsole-3.0"):Embed({ name = "Own" })
    function obj:Print(text) DEFAULT_CHAT_FRAME:AddMessage("|cff8ee6c2<Own>|r " .. text) end
    ctx.fire("PLAYER_ENTERING_WORLD", false, false) -- looks for new places to hook
    obj:Print("mine")
    local log = drain(ctx)
    ctx.eq(#log, 1, "one entry"); ctx.eq(log[1].method, "chat", "from chat")
    -- Also when the library's own function was hooked first.
    local late = LibStub("AceConsole-3.0"):Embed({ name = "Late" })
    ctx.fire("PLAYER_ENTERING_WORLD", false, false)
    late.Print = obj.Print
    ctx.fire("PLAYER_ENTERING_WORLD", false, false)
    late:Print("later"); ctx.eq(#drain(ctx), 1, "one entry after a late change")
end)

ct.test("a prefix in colored brackets is still the same message", function(ctx)
    senders(); drain(ctx)
    LibStub("LibSink-2.0"):RegisterSink("Bracket", "Bracket", "Bracket", function(_, text) DEFAULT_CHAT_FRAME:AddMessage("|cff8ee6c2[Alert]|r " .. text) end)
    ProbeSender.sink("Ready", "Bracket"); one(ctx, "bracket", "libsink", "Ready", "ProbeSender")
end)

ct.test("the game's own errors and pop-ups are not recorded", function(ctx)
    senders(); drain(ctx)
    local function game(file, code) return assert(loadstring(code, "@Interface/AddOns/" .. file)) end
    game("Blizzard_UIErrorsFrame/Mainline/UIErrorsFrame.lua", 'UIErrorsFrame:AddMessage("Not enough mana", 1, 0, 0, 1, 5) local done = true')()
    StaticPopupDialogs.GAME_ASKS = { text = "Learn %s?" }
    game("Blizzard_StaticPopup/StaticPopup.lua", 'StaticPopup_Show("GAME_ASKS", "Mining") local done = true')()
    local log = drain(ctx)
    ctx.eq(#log, 0, "entries, first: " .. tostring(log[1] and log[1].title))
    healthy(ctx)
    -- The simulator prints no tail calls. The game does, and one of them is in our own hook.
    local ours = "[Interface/AddOns/MissedThat/Sources/Areas.lua]:18: in function <x>\n[tail call]: ?\n[C]: in function 'pcall'\n"
        .. "[Interface/AddOns/MissedThat/Capture.lua]:14: in function <x>\n[Interface/AddOns/MissedThat/Capture.lua]:52: in function <x>\n"
    local blizzard = "[C]: in function 'AddMessage'\n[Interface/AddOns/Blizzard_UIErrorsFrame/Mainline/UIErrorsFrame.lua]:160: in function 'TryDisplayMessage'\n"
    ctx.eq(ctx.ns.FindSender(ours .. blizzard).kind, "game", "the game")
    ctx.eq(ctx.ns.FindSender(ours .. "[tail call]: ?\n" .. blizzard).kind, "unknown", "somebody hidden by a tail call")
    -- An addon put its own function in front, and we have not hooked that one yet.
    local wrapper = "[Interface/AddOns/Wrapper/W.lua]:3: in function 'AddMessage'\n"
    ctx.eq(ctx.ns.FindSender(ours .. wrapper .. blizzard, true).kind, "game", "the game through a wrapper")
    ctx.eq(ctx.ns.FindSender(ours .. "[tail call]: ?\n" .. blizzard, true).kind, "game", "the game through a wrapper that left a tail call")
    ctx.eq(ctx.ns.FindSender(ours .. wrapper .. "[Interface/AddOns/Other/O.lua]:3: in function <x>\n" .. blizzard, true).kind, "addon", "an addon through a wrapper")
    ctx.eq(ctx.ns.FindSender(ours .. "[Interface/AddOns/Other/Libs/AceHook-3.0/AceHook-3.0.lua]:3: in function <x>\n" .. blizzard, true).kind, "game", "the game through a library's wrapper")
    ctx.eq(ctx.ns.FindSender(ours .. wrapper .. "[Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua]:271: in function 'ParseText'\n", true).kind, "unknown", "a command that may be the skipped line")
    -- A command whose code sits in a library folder.
    ctx.eq(ctx.ns.FindSender(ours .. "[Interface/AddOns/Other/Libs/Cmd/Cmd.lua]:3: in function <x>\n" .. blizzard).kind, "unknown", "a library's own message")
end)

ct.test("error text that the game announced is not recorded, whoever shows it", function(ctx)
    senders(); drain(ctx)
    UIErrorsFrame:AddMessage("Spell is not ready yet.") -- this file is no addon, so the sender is unknown
    ctx.eq(#drain(ctx), 1, "without the event it is a notice")
    for _, event in ipairs({ { "UI_ERROR_MESSAGE", 5, "Spell is not ready yet." }, { "UI_INFO_MESSAGE", 5, "Objective Complete." }, { "SYSMSG", "Objective Complete.", 1, 1, 0 } }) do
        local text = type(event[2]) == "string" and event[2] or event[3]
        UIErrorsFrame:AddMessage(text) -- the game's own frame can hear the event first
        ctx.fire(unpack(event))
        ProbeSender.error(text); ProbeSender.error("mine")
        one(ctx, event[1], "error", "mine", "ProbeSender")
    end
    ctx.fire("UI_ERROR_MESSAGE", 5, "Out of range."); ProbeSender.sink("Out of range.", "UIErrorsFrame")
    ctx.eq(#drain(ctx), 0, "passed on through a library")
    ProbeSender.error("Objective Complete."); one(ctx, "later", "error", "Objective Complete.", "ProbeSender")
    healthy(ctx)
end)

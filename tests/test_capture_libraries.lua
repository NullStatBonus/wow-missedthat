-- LibSink, AceConsole, and libraries that come late.
-- Split by topic, so that no file needs more than CheckThat's 300 seconds.
local ct = ...
local H = require("capture_helpers")
local load, senders, drain, one, healthy = H.load, H.senders, H.drain, H.one, H.healthy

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

ct.test("an output that puts a label in front is still one notice", function(ctx)
    senders(); drain(ctx)
    LibStub("LibSink-2.0"):RegisterSink("Label", "Label", "Label", function(_, text) DEFAULT_CHAT_FRAME:AddMessage("[Alert] " .. text) end)
    ProbeSender.sink("Ready", "Label"); one(ctx, "label", "libsink", "Ready", "ProbeSender")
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

-- What each source records, and what it leaves out.
-- Split by topic, so that no file needs more than CheckThat's 300 seconds.
local ct = ...
local H = require("capture_helpers")
local load, senders, drain, one, healthy = H.load, H.senders, H.drain, H.one, H.healthy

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

ct.test("a typed command's text is a reply, and does not count as new", function(ctx)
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
    ProbeSender.print("quiet"); ctx.advance(1); ctx.eq(ctx.ns.Store.Summary().new, 0, "not counted")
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

ct.test("text sent before the history has loaded is not lost", function(ctx)
    load("ProbeSender")
    local S = ctx.ns.Store
    local add, tries = S.Add, 0
    S.Add = function(...) tries = tries + 1; return add(...) end
    ProbeSender.chat("early"); ctx.eq(tries, 0, "not saved in the same frame, when the history may not have loaded")
    S.Load()
    one(ctx, "early", "chat", "early", "ProbeSender")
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

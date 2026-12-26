-- In-game report. Saves counts, addon folder names and timings. Never saves message text.
local _, ns = ...
local P = MissedThatProbe
local issecret = _G.issecretvalue or function() return false end

local truth = { "chat", "print", "error", "raid", "popup", "timer", "deep", "tail", "ace", "sink", "toast" }

local function say(...) print("|cff66ccffMissedThatProbe|r", ...) end

-- Sends one notice of each kind from ProbeSender and checks the name found.
local function selfTest()
    local ok, why = C_AddOns.LoadAddOn("ProbeSender")
    if not ok then say("ProbeSender did not load:", tostring(why)) return end
    if LibStub then ProbeSender.embed() end
    P.Scan()
    local from = #P.log + 1
    for _, k in ipairs(truth) do
        if k == "sink" then if ProbeSender.obj.Pour then ProbeSender.sink("probe sink", "ChatFrame") end
        elseif k == "ace" then if ProbeSender.obj.Print then ProbeSender.ace("probe ace") end
        elseif k == "toast" then if ProbeSender.obj.SpawnToast then ProbeSender.toast("probe toast") end
        else ProbeSender[k]("probe " .. k) end
    end
    C_Timer.After(1, function()
        local out = {}
        for i = from, #P.log do
            local e = P.log[i]
            local k = e.text:match("probe (%a+)$")
            local got = e.sender == "ProbeSender" and "right" or e.sender and "WRONG" or "unknown"
            if k and ProbeSender[k] then out[k] = out[k] and ("TWICE: " .. out[k] .. ", " .. got) or got end
        end
        MissedThatProbeDB.selfTest = out
        for _, k in ipairs(truth) do say(k, out[k] or "not seen") end
    end)
end

-- Cost of one player chat line and one addon line, with this client's own stack reader.
local function cost()
    local text, n = "|Hplayer:A|h[A]|h: hello", 2000
    local f = CreateFrame("ScrollingMessageFrame")
    f:SetFontObject(GameFontNormal)
    local function run(t) local s = debugprofilestop(); for _ = 1, n do f:AddMessage(t) end return (debugprofilestop() - s) / n * 1000 end
    local plain = run("hello")
    local s = debugprofilestop()
    for _ = 1, n do debugstack(1, P.stackTop, P.stackBottom) end
    local stack = (debugprofilestop() - s) / n * 1000
    s = debugprofilestop()
    for _ = 1, n do local st = debugstack(1, P.stackTop, P.stackBottom); if not issecret(st) then ns.FindSender(st) end end
    local find = (debugprofilestop() - s) / n * 1000
    s = debugprofilestop()
    for _ = 1, n do local _ = text:find("|Hplayer:", 1, true) end
    MissedThatProbeDB.cost = { addMessage = plain, stack = stack, findSender = find, chatCheck = (debugprofilestop() - s) / n * 1000 }
    say(("microseconds: AddMessage %.1f, stack %.1f, stack and sender %.1f"):format(plain, stack, find))
end

local function report()
    local db = MissedThatProbeDB
    db.build = { GetBuildInfo() }
    db.errors, db.lastError, db.blocked = P.errors, P.lastError, P.blocked or 0
    db.secure = {}
    local function secure(label, t, k) if t and t[k] then local ok, by = issecurevariable(t, k); db.secure[label] = ok and "secure" or ("tainted by " .. tostring(by)) end end
    secure("StaticPopup_Show", _G, "StaticPopup_Show"); secure("RaidNotice_AddMessage", _G, "RaidNotice_AddMessage")
    secure("ChatFrame1.AddMessage", ChatFrame1, "AddMessage"); secure("UIErrorsFrame.AddMessage", UIErrorsFrame, "AddMessage")
    secure("RaidWarningFrame.AddMessage", RaidWarningFrame, "AddMessage")
    db.seen, db.dropped = db.seen or {}, db.dropped or {}
    for _, e in ipairs(P.log) do
        local at = db.seen[e.place] or {}
        db.seen[e.place] = at
        local k = e.method .. " / " .. (e.sender or "unknown") .. " / " .. e.confidence
        at[k] = (at[k] or 0) + 1
    end
    for place, whys in pairs(P.dropped) do
        local at = db.dropped[place] or {}
        db.dropped[place] = at
        for why, n in pairs(whys) do at[why] = (at[why] or 0) + n end
    end
    say("errors", P.errors, "blocked actions", db.blocked)
    for k, v in pairs(db.secure) do say(k, v) end
    for at, list in pairs(db.seen) do for k, n in pairs(list) do say(at, k, n) end end
    for at, list in pairs(db.dropped) do for k, n in pairs(list) do say(at, "dropped:", k, n) end end
    P.log, P.dropped = {}, {}
end

SLASH_MISSEDTHATPROBE1 = "/mtprobe"
SlashCmdList.MISSEDTHATPROBE = function(msg)
    MissedThatProbeDB = MissedThatProbeDB or {}
    msg = msg:lower():match("%a+") or ""
    if msg == "test" then selfTest() elseif msg == "cost" then cost() elseif msg == "report" then report()
    else say("/mtprobe test, /mtprobe cost, /mtprobe report") end
end

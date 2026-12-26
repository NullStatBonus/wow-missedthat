-- Post-hooks only: nothing here replaces a function, so the source has already shown its message when we look.
local _, ns = ...
local P = { log = {}, errors = 0, lastError = nil, dropped = {}, off = {}, frameRule = true, stackTop = 30, stackBottom = 15 }
_G.MissedThatProbe = P

local issecret = _G.issecretvalue or function() return false end
local slots = setmetatable({}, { __mode = "k" })   -- table -> { [name] = token of the hook in use }
local ours = setmetatable({}, { __mode = "k" })    -- function that carries our hook -> its token
local chatAt = -1                                   -- GetTime() of the last player chat event
local pending = {}

P.place = "world"
local function drop(why)
    local d = P.dropped[P.place]
    if not d then d = {}; P.dropped[P.place] = d end
    d[why] = (d[why] or 0) + 1
end
local function anySecret(...)
    for i = 1, select("#", ...) do if issecret((select(i, ...))) then return true end end
    return false
end
P.anySecret = anySecret

-- Hooks tbl[name] once. When another addon replaces the function later, the next scan hooks the replacement and the old
-- hook goes quiet, so a line is never recorded twice. When the earlier function comes back, its hook speaks again.
local function attach(tbl, name, source, fn)
    if type(name) ~= "string" then return end
    local current, s = tbl[name], slots[tbl]
    if type(current) ~= "function" then return end
    if ours[current] then
        if s and s[name] then s[name] = ours[current] end
        return
    end
    if not s then s = {}; slots[tbl] = s end
    local token = {}
    s[name] = token
    local function run(...) return fn(not ours[tbl[name]], ...) end
    hooksecurefunc(tbl, name, function(...)
        if s[name] ~= token or P.off[source] then return end
        local ok, err = pcall(run, ...)
        if not ok then
            P.errors = P.errors + 1
            -- only the place: the error's words could hold the message
            P.lastError = not issecret(err) and type(err) == "string" and err:match("^[^:]-MissedThatProbe[/\\](%a+%.lua:%d+): ") or "unknown place"
        end
    end)
    if tbl[name] ~= current then ours[tbl[name]] = token end
end

local function flush()
    P.flushing = nil
    for i = 1, #pending do
        local e = pending[i]
        if P.frameRule and e.at == chatAt then drop("same frame as player chat")
        else P.log[#P.log + 1] = e end
        pending[i] = nil
    end
end
P.Flush = flush

local function add(e)
    e.place = P.place
    pending[#pending + 1] = e
    if not P.flushing then P.flushing = true; C_Timer.After(0, flush) end
    return e
end

-- A library message also reaches the chat, error or raid hook, and those run first. The library hook then removes what
-- they kept for the same message. text nil: the library hook refused the message, so everything from this call goes.
-- Libraries add only a prefix (icon, colour, the addon's name and a colon) and a closing colour code.
local function sameMessage(shown, text)
    if shown:sub(-2) == "|r" and text:sub(-2) ~= "|r" then shown = shown:sub(1, -3) end
    if shown:sub(-#text) ~= text then return false end
    local before = shown:sub(1, -#text - 1)
    return before == "" or before:find("|t ?$") or before:find(": $") or before:find("|c%x%x%x%x%x%x%x%x$")
end
local function takeBack(lib, text)
    for i = #pending, 1, -1 do
        local e = pending[i]
        if e.at ~= GetTime() then break end
        if e.via and e.via[lib] then
            if not text or sameMessage(e.text, text) then table.remove(pending, i) else e.via[lib] = nil end
        end
    end
end
local function refuse(lib, why)
    if lib then takeBack(lib) end
    drop(why)
end

local function isPlayerChat(text)
    return text:find("|Hplayer:", 1, true) or text:find("|HBNplayer:", 1, true) or text:find("|Hchannel:", 1, true)
        or text:find("|HplayerCommunity:", 1, true) or text:find("|HplayerGM:", 1, true) or text:find("|K", 1, true)
end

local function findSender()
    local stack = debugstack(3, P.stackTop, P.stackBottom)
    if issecret(stack) then return nil, "protected" end
    return ns.FindSender(stack)
end

-- replaced: another addon now wraps the hooked function, so the nearest addon on the stack may be the wrapper.
local function record(method, replaced, text, title, lib, name)
    if anySecret(text, title, name) then return refuse(lib, "protected") end
    if type(text) ~= "string" and type(text) ~= "number" then return refuse(lib, "no text") end
    text = tostring(text)
    if text == "" then return refuse(lib, "no text") end
    if isPlayerChat(text) then return refuse(lib, "player chat link") end
    local sender, kind, confidence, via = findSender()
    if kind == "protected" then return refuse(lib, "protected") end
    if kind == "chat" then return refuse(lib, "chat event") end
    if lib then
        takeBack(lib, text)
        if via then via[lib] = nil end -- this entry stands for the whole call; an outer library may still take it over
    end
    if kind == "game" then return drop("game") end
    if replaced then sender, confidence = nil, "unknown" end
    return add({ at = GetTime(), method = method, text = text, title = title, sender = sender, name = name,
        confidence = confidence, via = via })
end

-- The client, and chat addons that draw player chat themselves, pass a chat type id after the colours. Notices do not.
local function onChat(replaced, _, text, _, _, _, id)
    if issecret(id) or id ~= nil then return drop("chat type id") end
    record("chat", replaced, text)
end
local function onError(replaced, _, text) record("error", replaced, text) end
local function onRaid(replaced, _, text) record("raid", replaced, text) end

local function onPopup(replaced, which, a, b)
    if anySecret(which, a, b) then return drop("protected") end
    local info = type(which) == "string" and StaticPopupDialogs[which]
    local text = info and info.text
    if issecret(text) then return drop("protected") end
    if type(text) ~= "string" then text = which end
    local ok, full = pcall(string.format, text, a, b)
    record("popup", replaced, ok and full or text)
end

local function objectName(obj)
    if type(obj) ~= "table" then return nil end
    local ok, name = pcall(tostring, obj)
    if ok and not issecret(name) and not name:find("^table: ") then return name end
end

local function printed(replaced, self, ...)
    if anySecret(...) then return refuse("AceConsole-3.0", "protected") end
    local out, first = {}, 1
    local a = ...
    if type(a) == "table" and a.AddMessage then first = 2 end
    for i = first, select("#", ...) do out[#out + 1] = tostring((select(i, ...))) end
    return replaced, self, out
end
local function onPrint(replaced, self, ...)
    local r, s, out = printed(replaced, self, ...)
    if out then record("aceconsole", r, table.concat(out, " "), nil, "AceConsole-3.0", objectName(s)) end
end
local function onPrintf(replaced, self, ...)
    local r, s, out = printed(replaced, self, ...)
    if not out then return end
    local ok, text = pcall(string.format, unpack(out))
    record("aceconsole", r, ok and text or out[1], nil, "AceConsole-3.0", objectName(s))
end

local function onSink(replaced, addon, text) record("libsink", replaced, text, nil, "LibSink-2.0", objectName(addon)) end

-- builtOver: how many toasts were active when a template's constructor ran, so an empty toast, which LibToast throws
-- away, is not confused with the one before it. waiting: senders of the queued toasts, in LibToast's own first in,
-- first out order. Only the names are kept, never the queued rows, which hold the message.
local builtOver, waiting = nil, {}
local function onToast(replaced, _, template)
    local lib = LibStub("LibToast-1.0")
    local active, queue, over = lib.active_toasts, lib.queued_toasts, builtOver
    builtOver = nil
    local from, released = nil, 0
    while #waiting > #queue do from = table.remove(waiting, 1); released = released + 1 end
    if released ~= 1 then from = nil end
    if not over and released == 0 and #queue > #waiting then
        while #waiting < #queue - 1 do waiting[#waiting + 1] = false end
        local sender, kind, confidence = findSender()
        waiting[#waiting + 1] = kind == "addon" and not replaced and { sender, confidence } or false
        return
    end
    if type(template) ~= "string" then return end -- LibSink sent it to LibToast; the LibSink hook records it
    if not over or #active ~= over + 1 then return end
    local toast = active[#active]
    local title, text = toast.title:GetText(), toast.text:GetText()
    if anySecret(title, text) then return refuse("LibToast-1.0", "protected") end
    local e = record("libtoast", replaced, text or title, title, "LibToast-1.0")
    if e and not e.sender and from then e.sender, e.confidence = from[1], from[2] end
end
local function onTemplate() builtOver = #LibStub("LibToast-1.0").active_toasts end

local function lib(name) return LibStub and LibStub.GetLibrary and LibStub:GetLibrary(name, true) end

function P.Scan()
    for i = 1, NUM_CHAT_WINDOWS or 10 do
        local f = _G["ChatFrame" .. i]
        if f and f ~= _G.COMBATLOG and i ~= 2 then attach(f, "AddMessage", "chat", onChat) end
    end
    if UIErrorsFrame then attach(UIErrorsFrame, "AddMessage", "error", onError) end
    -- Forever: every raid warning ends in this method. Era: the global.
    if RaidWarningFrame and RaidWarningFrame.AddMessage then attach(RaidWarningFrame, "AddMessage", "raid", onRaid)
    else attach(_G, "RaidNotice_AddMessage", "raid", onRaid) end
    attach(_G, "StaticPopup_Show", "popup", onPopup)

    local ace = lib("AceConsole-3.0")
    if ace then
        attach(ace, "Print", "aceconsole", onPrint); attach(ace, "Printf", "aceconsole", onPrintf)
        for obj in pairs(ace.embeds or {}) do attach(obj, "Print", "aceconsole", onPrint); attach(obj, "Printf", "aceconsole", onPrintf) end
    end
    local sink = lib("LibSink-2.0")
    if sink then
        attach(sink, "RegisterSink", "libsink", P.Scan)
        for obj in pairs(sink.embeds or {}) do attach(obj, "RegisterSink", "libsink", P.Scan) end
    end
    if sink then for name in pairs(sink.handlers or {}) do if name ~= "MissedThat" then attach(sink.handlers, name, "libsink", onSink) end end end
    local toast = lib("LibToast-1.0")
    if toast then
        attach(toast, "Spawn", "libtoast", onToast)
        for obj in pairs(toast.embeds or {}) do attach(obj, "SpawnToast", "libtoast", onToast) end
        for name in pairs(toast.templates or {}) do attach(toast.templates, name, "libtoast", onTemplate) end
        attach(toast, "Register", "libtoast", P.Scan)
        for obj in pairs(toast.embeds or {}) do attach(obj, "RegisterToast", "libtoast", P.Scan) end
    end
end

local CHAT = { "SAY", "YELL", "EMOTE", "TEXT_EMOTE", "WHISPER", "WHISPER_INFORM", "BN_WHISPER", "BN_WHISPER_INFORM", "PARTY", "PARTY_LEADER",
    "RAID", "RAID_LEADER", "RAID_WARNING", "GUILD", "OFFICER", "CHANNEL", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER", "COMMUNITIES_CHANNEL" }
local f = CreateFrame("Frame")
for _, kind in ipairs(CHAT) do pcall(f.RegisterEvent, f, "CHAT_MSG_" .. kind) end
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do f:RegisterEvent(e) end
f:SetScript("OnEvent", function(_, event, arg1)
    if event:find("^CHAT_MSG_") then chatAt = GetTime(); return end -- the message itself is never read
    if event:find("^ADDON_ACTION_") then
        if arg1 == "MissedThatProbe" then P.blocked = (P.blocked or 0) + 1 end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        local _, kind = IsInInstance()
        P.place = (kind == "none" or not kind) and "world" or kind
    end
    P.Scan()
end)
P.Scan()

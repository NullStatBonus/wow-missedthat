-- Watches what other addons show and passes it to the store. Post-hooks only: the source has already shown its message
-- when we look, and our errors never reach it.
local name, ns = ...
local Capture = { sources = {}, errors = 0 }
ns.Capture = Capture

local slots = setmetatable({}, { __mode = "k" }) -- [table] = { [method] = token of the hook in use }
local ours = setmetatable({}, { __mode = "k" })  -- [function that carries our hook] = its token
local pending = {}                               -- what the hooks saw since the last flush, in order
local chats = {}                                 -- [GetTime()] = true: player chat came in this frame
local gameErrors = {}                            -- [GetTime()] = { text, ... }: what the game itself wrote as error text
local flushing

local function guarded(fn, ...)
    local ok, err = pcall(fn, ...)
    if ok then return true end
    Capture.errors = Capture.errors + 1
    -- Keep only the place. The words of an error could hold the message.
    Capture.lastError = not ns.Protected(err) and type(err) == "string" and err:match("([%a/\\]+%.lua:%d+): ") or "unknown place"
end

Capture.Guarded = guarded

function Capture.AnyProtected(...)
    for i = 1, select("#", ...) do if ns.Protected((select(i, ...))) then return true end end
    return false
end

-- Calls fn(replaced, ...) after every tbl[method](...). When another addon replaces the method later, the next scan
-- hooks the replacement and the old hook goes quiet. When the earlier one comes back, its hook speaks again.
-- replaced: a wrapper that we have not hooked yet is in front, so the nearest addon on the stack may be that wrapper.
-- Another addon that only listens, as we do, leaves the function secure and is never on the stack.
-- known: when given, only these functions are hooked. An addon's own function of the same name is not the library's.
function Capture.Attach(tbl, method, fn, known)
    if type(method) ~= "string" then return end
    local current, slot = tbl[method], slots[tbl]
    if type(current) ~= "function" then return end
    if known and not known[current] and not ours[current] then return end
    if ours[current] then
        if slot and slot[method] then slot[method] = ours[current] end
        return
    end
    if not slot then slot = {}; slots[tbl] = slot end
    local token = {}
    slot[method] = token
    local function run(...) return fn(not ours[tbl[method]] and not issecurevariable(tbl, method), ...) end
    hooksecurefunc(tbl, method, function(...)
        if slot[method] == token then guarded(run, ...) end
    end)
    if tbl[method] ~= current then ours[tbl[method]] = token end
end

-- What the game itself tells has this in place of an addon folder. No folder can have such a name.
Capture.GAME = "<game>"
local titles = { [Capture.GAME] = ns.L["World of Warcraft"] }
local function titleOf(addon)
    if titles[addon] == nil then
        local ok, _, title = pcall(C_AddOns.GetAddOnInfo, addon)
        titles[addon] = ok and type(title) == "string" and ns.Plain(title) or addon
    end
    return titles[addon]
end

local PLAYER = { "|Hplayer:", "|HBNplayer:", "|Hchannel:", "|HplayerCommunity:", "|HplayerGM:", "|K" }
local function isPlayerChat(text)
    for _, link in ipairs(PLAYER) do if text:find(link, 1, true) then return true end end
end

function Capture.IsPlayerChat(title, detail)
    return type(title) == "string" and isPlayerChat(title) or type(detail) == "string" and isPlayerChat(detail)
end

-- For text that arrives up to a frame after its addon sent it. Call this when it arrives, and call the answer on the next
-- frame, when all chat of that frame is known: whether player chat came in the frame of the text or the one before.
local recent = 0            -- player chat that came in this frame or the one before
local lastChat, chatBefore  -- the last two frames with player chat
function Capture.ChatNear()
    local before, at = recent > 0, GetTime()
    return function() return before or lastChat == at or chatBefore == at end
end

-- Libraries only add something in front of a message and a closing color code.
local function sameMessage(shown, text, again)
    if shown:sub(-#text) ~= text then return not again and shown:sub(-2) == "|r" and sameMessage(shown:sub(1, -3), text, true) end
    local before = shown:sub(1, -#text - 1):gsub("|r", "")
    return before == "" or before:find("|t ?$") or before:find("[:%]] ?$") or before:find("|c%x%x%x%x%x%x%x%x$")
end

-- A library message also reached a chat, error or raid hook, and those ran first. The library's own notice then takes
-- back theirs. text nil: the library's message may not be kept, so everything from its call goes.
local function takeBack(kept, lib, at, text)
    for i = #kept, 1, -1 do
        local e = kept[i]
        if e.at ~= at then break end
        if e.via and e.via[lib] then
            if not text or sameMessage(e.title, text) then table.remove(kept, i) else e.via[lib] = nil end
        end
    end
end

local function usable(v) return type(v) == "string" and v ~= "" or type(v) == "number" end

-- Marks what may not be kept, without looking at any text: a refused message, and what its library showed for it.
local function refuse(seen, i)
    local e = seen[i]
    for _, sender in ipairs(e.queued or {}) do e.refused = e.refused or sender.private end
    if e.from.kind == "protected" or e.from.kind == "chat" then e.refused = true end
    if not (e.refused and e.lib) then return end
    for n = i - 1, 1, -1 do
        local old = seen[n]
        if old.at ~= e.at or old.lib == e.lib then return end -- an earlier call
        if old.from and old.from.via and old.from.via[e.lib] then old.refused = true end
    end
end

local function sort(kept, e)
    local from, lib = e.from, e.lib
    if e.refused then return end
    if e.leave then
        if ns.Store.off[e.method] then return takeBack(kept, lib, e.at) end
        for _, old in ipairs(kept) do if old.at == e.at and old.via then old.via[lib] = nil end end
        return
    end
    if e.queued then
        -- This text may have waited in a queue, and another addon may have let it out. Name a sender only without doubt.
        local sender = #e.queued == 1 and e.queued[1] or {}
        if from.addon and from.addon ~= sender.addon then sender = {} end
        from.addon, from.sure = sender.addon, sender.sure or "unknown"
        from.kind = from.addon and "addon" or "unknown"
    end
    if not usable(e.title) then e.title, e.detail = e.detail, nil end
    if not usable(e.title) then
        if lib then takeBack(kept, lib, e.at) end
        return
    end
    e.title, e.detail = tostring(e.title), usable(e.detail) and tostring(e.detail) or nil
    if isPlayerChat(e.title) or e.detail and isPlayerChat(e.detail) then
        if lib then takeBack(kept, lib, e.at) end
        return
    end
    if lib then
        takeBack(kept, lib, e.at, e.detail or e.title)
        if from.via then from.via[lib] = nil end -- an outer library may still take this one over
    end
    if from.kind == "game" or ns.Store.off[e.method] then return end
    -- The stack does not always show the game, and some addons show its errors again.
    for _, text in ipairs(gameErrors[e.at] or {}) do if text == e.title or text == e.detail then return end end
    if e.reply and from.typed then e.type = "reply" end
    if e.window then
        -- The same line in another window is the same notice.
        for _, old in ipairs(kept) do
            if old.windows and old.at == e.at and not old.windows[e.window] and old.title == e.title
                and old.addon == from.addon and old.type == e.type and old.method == e.method then
                old.windows[e.window] = true
                return
            end
        end
        e.windows = { [e.window] = true }
    end
    e.addon, e.sure, e.via = from.addon, from.sure, from.via
    kept[#kept + 1] = e
end

-- Runs on the next frame, for the frames that are over. Only then is it known whether player chat came in the same frame
-- as a notice. Until then no text is compared or searched, and text from such a frame never is.
local function flush()
    local now, seen, wait, kept = GetTime(), {}, {}, {}
    for _, e in ipairs(pending) do
        if e.at == now then wait[#wait + 1] = e
        elseif e.check then e.check.private = chats[e.at]
        elseif not chats[e.at] then seen[#seen + 1] = e end
    end
    pending, chats, flushing = wait, { [now] = chats[now] }, wait[1] ~= nil
    if flushing then C_Timer.After(0, flush) end
    for i in ipairs(seen) do refuse(seen, i) end
    for _, e in ipairs(seen) do guarded(sort, kept, e) end
    gameErrors = { [now] = gameErrors[now] }
    for _, e in ipairs(kept) do
        e.name = e.addon and titleOf(e.addon) or e.name
        guarded(function() e.clues = ns.Clues.At(e) end)
        if e.method ~= "api" and e.method ~= "game" then guarded(function()
            local category, urgency = ns.Known.Find(e.addon, e.title)
            if category then e.category, e.urgency, e.listed = e.category or category, e.urgency or urgency, true end
        end) end
        guarded(function()
            local entry = ns.Store.Add(e)
            if entry then
                if e.saved then e.saved(entry) end
                ns.Moments.Added(entry); ns.Toasts.Offer(entry)
            end
        end)
    end
end
local function push(e)
    e.at, e.moment = GetTime(), ns.Moments.Id()
    pending[#pending + 1] = e
    if not flushing then flushing = true; C_Timer.After(0, flush) end
end

-- For a notice whose sender is certain. saved(entry) runs when it is in the history.
function Capture.Push(method, addon, notice)
    notice.method, notice.from = method, { kind = "addon", addon = addon, sure = "known" }
    push(notice)
end

function Capture.Sender(wrapped)
    local stack = debugstack(3, 30, 15)
    if ns.Protected(stack) then return { kind = "protected" } end
    return ns.FindSender(stack, wrapped)
end

-- A library showed a message that may not be kept.
function Capture.Refuse(method, lib) push({ method = method, lib = lib, refused = true, from = {} }) end

-- The library's hook leaves this message to the hook of the place that showed it.
function Capture.Leave(method, lib, queued)
    push({ method = method, lib = lib, queued = queued, leave = true, from = {} })
end

-- Marks sender.private on the next frame, when player chat came in this frame. For text that shows later.
function Capture.Check(sender) push({ check = sender }) end

-- Keep one notice until the next frame.
-- notice: title, detail, name, type, reply (a typed command can print it), window (the chat window that showed it).
-- queued: the senders of the messages that just left a library's queue, when this is one of them.
-- lib: the library whose hook is asking.
-- Hooks pass values on as they are. They never call tostring on them, because that can run code of the addon again.
function Capture.Record(method, replaced, notice, lib)
    if Capture.AnyProtected(notice.title, notice.detail, notice.name) then
        ns.Moments.Unread()
        if lib then Capture.Refuse(method, lib) end
        return
    end
    local seen = Capture.Sender(replaced)
    if replaced then seen.addon, seen.sure = nil, "unknown" end
    notice.method, notice.lib, notice.from = method, lib, seen
    push(notice)
end

-- The value as text, or nil when only the addon's own code could turn it into text.
function Capture.Plain(v)
    local kind = type(v)
    if kind == "string" or kind == "number" or kind == "boolean" then return tostring(v) end
end

-- The name of an AceAddon object. Used only when the sender's folder is not known.
function Capture.ObjectName(object)
    local name = type(object) == "table" and rawget(object, "name")
    if type(name) == "string" then return name end
end

function Capture.Library(id) return LibStub and LibStub.GetLibrary and LibStub:GetLibrary(id, true) end

-- scan looks for places to hook. It runs again whenever an addon loads, so it must be safe to repeat.
function Capture.Source(id, scan) Capture.sources[#Capture.sources + 1] = { id = id, scan = scan } end
function Capture.Scan() for _, source in ipairs(Capture.sources) do guarded(source.scan) end end

local CHAT = { "SAY", "YELL", "EMOTE", "TEXT_EMOTE", "WHISPER", "WHISPER_INFORM", "BN_WHISPER", "BN_WHISPER_INFORM", "PARTY",
    "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "GUILD", "OFFICER", "CHANNEL", "INSTANCE_CHAT",
    "INSTANCE_CHAT_LEADER", "COMMUNITIES_CHANNEL" }
local ERRORS = { UI_ERROR_MESSAGE = 2, UI_INFO_MESSAGE = 2, SYSMSG = 1 } -- which value is the text
local frame = CreateFrame("Frame")
for event in pairs(ERRORS) do frame:RegisterEvent(event) end
for _, kind in ipairs(CHAT) do pcall(frame.RegisterEvent, frame, "CHAT_MSG_" .. kind) end
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD" }) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent", function(_, event, ...)
    if ERRORS[event] then
        local text, now = select(ERRORS[event], ...), GetTime()
        if ns.Protected(text) or type(text) ~= "string" then return end
        if #pending == 0 then gameErrors = { [now] = gameErrors[now] } end
        gameErrors[now] = gameErrors[now] or {}
        table.insert(gameErrors[now], text) -- compared on the next frame, like all text
        return
    end
    if not event:find("^CHAT_MSG_") then return Capture.Scan() end
    if #pending == 0 then chats = {} end
    recent = recent + 1
    local left = 2
    local function pass()
        left = left - 1
        if left == 0 then recent = recent - 1 else C_Timer.After(0, pass) end
    end
    C_Timer.After(0, pass)
    local now = GetTime()
    if lastChat ~= now then lastChat, chatBefore = now, lastChat end
    chats[now] = true -- the chat message itself is never read
end)

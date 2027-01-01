-- The open door: what other addons may call. docs/API.md explains it to their authors.
local _, ns = ...
local S, Capture = ns.Store, ns.Capture
local API = { BURST = 10, EVERY = 1, LONGEST = 30 * 86400 } -- an addon may send BURST at once, and then one in EVERY seconds
ns.API = API

local senders = {} -- [folder] = { open, waiting = { [key] = its notice until the next frame } }
local buckets = {} -- [folder] = { left, at }. A new registration does not fill it again.

-- Only the title and the detail may hold links, and both are checked when all chat of the frame is known.
local function word(v, most) return v == nil or type(v) == "string" and #v <= most and not v:find("|", 1, true) end
local function long(v, most) return v == nil or type(v) == "string" and #v <= most end
local function allowed(id)
    local now, from = GetTime(), buckets[id]
    from.left, from.at = math.min(API.BURST, from.left + (now - from.at) / API.EVERY), now
    if from.left < 1 then return end
    from.left = from.left - 1
    return true
end

-- Copies what we know of the notice. Returns nil and a reason when it cannot be used.
local FIELDS = { "title", "detail", "type", "category", "urgency", "image", "key", "needs", "expires", "open", "private" }
local function read(notice)
    if ns.Protected(notice) or type(notice) ~= "table" then return nil, "notice" end
    local n = {}
    for _, field in ipairs(FIELDS) do
        local v = rawget(notice, field)
        if ns.Protected(v) then return nil, "protected" end
        n[field] = v
    end
    if type(n.title) ~= "string" or not n.title:find("%S") then return nil, "title" end
    if not long(n.detail, 4000) or #n.title > 4000 then return nil, "detail" end
    if not word(n.key, 100) or n.key == "" then return nil, "key" end
    if (n.needs or n.open) and not n.key then return nil, "key" end
    if n.private and (n.needs or n.open) then return nil, "private" end -- what is not saved cannot wait
    local left = type(n.expires) == "number" and n.expires - S.now() -- a time as time() gives it
    if n.expires ~= nil and not (left and left > 0 and left <= API.LONGEST) then return nil, "expires" end
    for _, field in ipairs({ "type", "category", "urgency" }) do if not word(n[field], 40) then return nil, field end end
    if n.image ~= nil and type(n.image) ~= "number" and not word(n.image, 260) then return nil, "image" end
    return n
end

local function send(id, from, notice)
    if from.released then return nil, "released" end
    local n, why = read(notice)
    if not n then return nil, why end
    if not allowed(id) then return nil, "flood" end
    if S.off.api then return nil, "off" end
    -- Shown, and never saved. LibThatThat draws it, and keeps the player's mute and highest level for this addon.
    if n.private then
        local source = ns.OnScreen.Source()
        if not source or S.account.noToasts then return nil, "off" end
        return source.Send({ type = "line", title = ns.Literal(ns.Plain(n.title)), detail = n.detail and ns.Literal(ns.Plain(n.detail)) or nil, category = n.category, urgency = n.urgency,
            image = n.image, private = true, origin = { id = id, title = id } })
    end
    local needs, expires = n.needs == true, n.expires and math.floor(n.expires)
    n.kind = n.type
    n.opens, n.open, n.needs, n.expires = n.open == true and from.open ~= nil, nil, nil, nil
    if n.key then from.waiting[n.key] = n end
    -- The same key again is news about the same thing, so it takes the place of the old.
    n.saved = function(entry)
        if n.key and from.waiting[n.key] == n then from.waiting[n.key] = nil end
        entry.opens = n.opens or nil
        local old = entry.key and S.FindKey(id, entry.key, entry)
        if old then
            -- Sent through LibThatThat as well, which has shown it.
            if old.method == "libthatthat" and entry.at - old.at <= 5 then entry.result = "shown" end
            S.Remove(old)
        end
        if needs and not n.over then S.Keep(entry, "addon", expires) elseif entry.key then S.DoneKey(id, entry.key) end
    end
    Capture.Push("api", id, n)
    return true
end

local function done(id, from, key)
    if from.released then return nil, "released" end
    if ns.Protected(key) or type(key) ~= "string" then return nil, "key" end
    -- Sent in this frame, and over before it was saved.
    local early, found = from.waiting[key], S.DoneKey(id, key)
    if early then early.over = true; from.waiting[key] = nil end
    if found then ns.Changed() end
    return found ~= nil or early ~= nil
end

-- Our errors never reach the caller.
local function safe(fn, ...)
    local said, why
    if not Capture.Guarded(function(...) said, why = fn(...) end, ...) then return nil, "error" end
    return said, why
end

-- What came from each addon in this session, for its author: numbers and reasons, never what a notice says.
local tally = {}
local function counted(id, said, why)
    local one = tally[id] or { good = 0, bad = {} }
    tally[id] = one
    if said then one.good = one.good + 1 else one.bad[tostring(why)] = (one.bad[tostring(why)] or 0) + 1 end
    return said, why
end
function API.Check(id)
    for known, one in pairs(tally) do
        if strlower(known) == strlower(id) then
            local bad = {}
            for why, n in pairs(one.bad) do bad[#bad + 1] = why .. " " .. n end
            table.sort(bad)
            return known, one.good, table.concat(bad, ", "), senders[known] ~= nil
        end
    end
end

local function register(id, options, caller)
    if ns.Protected(id) or type(id) ~= "string" then return nil, "id" end
    if not S.account then return nil, "loading" end
    -- Nobody can speak for another addon.
    if caller.kind ~= "addon" or caller.addon ~= id or caller.direct ~= id then return nil, "caller" end
    local open = type(options) == "table" and rawget(options, "open") or nil
    if type(open) ~= "function" then open = nil end
    local from = { open = open, waiting = {} }
    buckets[id] = buckets[id] or { left = API.BURST, at = GetTime() }
    if senders[id] then senders[id].released = true end
    senders[id] = from
    return {
        Send = function(notice) return counted(id, safe(send, id, from, notice)) end,
        Done = function(key) return safe(done, id, from, key) end,
        Release = function() from.released = true; if senders[id] == from then senders[id] = nil end end,
    }
end

-- Whether the addon of a notice can open something for it now.
function API.CanOpen(n) return n.opens == true and n.addon ~= nil and senders[n.addon] ~= nil and senders[n.addon].open ~= nil end
-- Only from a real click. An error in it belongs to that addon, and the game reports it.
function API.Open(n) if API.CanOpen(n) then xpcall(senders[n.addon].open, geterrorhandler(), n.key) end end

MissedThat = {
    version = 1,
    Register = function(id, options)
        local caller = { kind = "unknown" }
        Capture.Guarded(function() caller = Capture.Sender() end)
        local handle, why = safe(register, id, options, caller)
        if not handle and caller.addon then counted(caller.addon, nil, why) end
        return handle, why
    end,
    -- How many notices the player has not seen. A number only, never what they say.
    UnreadCount = function() return S.account and S.Summary().new or 0 end,
}

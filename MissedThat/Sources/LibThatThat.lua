-- Notices that addons send through LibThatThat. They name their sender, so nothing has to be found out.
-- Does nothing while the loaded LibThatThat has no shared notices.
local _, ns = ...
local Capture, S = ns.Capture, ns.Store
local LIB, METHOD = "LibThatThat-1.0", "libthatthat"

-- What happened to a notice on screen. Only a shown notice expires. Later events do not undo that it was shown.
local RESULT = { shown = "shown", expired = "shown", waited = "waited", skipped = "skipped", muted = "muted", cancelled = "cancelled" }
local OVER = { expired = true, skipped = true, muted = true, cancelled = true } -- nothing comes after these
local entries, listener, cleared = {}, nil, S.cleared -- [notice ID] = its entry, or false when it may not be kept. IDs start again after a reload.

local function heard(event, r, off, withChat, moment)
    if type(r) ~= "table" then return end
    for _, v in pairs(r) do if ns.Protected(v) then return end end
    if ns.Protected(event) or r.id == nil then return end
    if not RESULT[event] and event ~= "updated" then return end -- news that this version does not know
    -- What the player deleted does not come back with news about it.
    if cleared ~= S.cleared then
        for id in pairs(entries) do entries[id] = false end
        cleared = S.cleared
    end
    local e = entries[r.id]
    if e == false then return end
    -- What came while this was switched off, or just before the history was deleted, stays out, also when its end comes later.
    if off then entries[r.id] = not OVER[event] and e or false; return end
    local result = e and e.result == "shown" and "shown" or RESULT[event] or e and e.result
    if e and event ~= "updated" then
        if e.result ~= result then e.result = result; ns.Changed() end
        if OVER[event] then entries[r.id] = false end
        return
    end
    if r.temporary or r.private or withChat() or Capture.IsPlayerChat(r.title, r.detail) or Capture.IsPlayerChat(r.key, r.type) or Capture.IsPlayerChat(r.category, r.image) then entries[r.id] = e or false; return end
    -- Its addon also sent it straight to us. One of them is enough, and this one is on the screen already.
    local twin = not e and type(r.key) == "string" and S.FindKey(r.origin or r.source, r.key)
    if twin and twin.method == "api" and S.now() - twin.at <= 5 then twin.result = "shown"; entries[r.id] = false; return end
    -- News about a notice takes the place of the old. Each notice has its own entry; the list puts alike ones together.
    if e then
        if type(r.title) ~= "string" or not r.title:find("%S") then return end
        S.Remove(e)
    end
    -- Two addons can use the same word when they send for a third. A line break cannot be mistaken for a part of a normal word.
    local kind = r.origin and r.origin ~= r.source and type(r.type) == "string" and tostring(r.source) .. "\n" .. r.type or r.type
    e = S.Add({ method = METHOD, id = S.account.session .. "." .. tostring(r.id), addon = r.origin or r.source, name = r.originTitle or r.sourceTitle,
        by = r.origin and r.origin ~= r.source and (r.sourceTitle or r.source) or nil, kind = kind, sent = event ~= "updated" and r.at or nil,
        type = r.type, title = r.title, detail = r.detail, image = r.image, urgency = r.urgency or r.requested, category = r.category, result = result,
        key = type(r.key) == "string" and r.key or nil, moment = e and e.moment or moment })
    if e and type(r.count) == "number" and r.count >= 1 and r.count % 1 == 0 then e.count = r.count end
    entries[r.id] = e and not OVER[event] and e or false
end

Capture.Source(METHOD, function()
    if listener or not S.account then return end -- the store must be ready
    local lib = Capture.Library(LIB)
    if not lib or not lib.ObserveNotices then return end
    -- Each record is a copy for us. It waits a frame, until all chat of its own frame is known.
    local waiting = {}
    local function no() return false end
    listener = lib.ObserveNotices("MissedThat", function(event, r)
        -- Chat that comes while we start says nothing about a notice from before. News about it can come from that chat.
        local at = type(r) == "table" and r.at
        local old = not ns.Protected(event) and event ~= "updated" and not ns.Protected(at) and type(at) == "number" and time() - at > 1
        waiting[#waiting + 1] = { event, r, S.off[METHOD], S.cleared, old and no or Capture.ChatNear(), not old and ns.Moments.Id() or nil }
        if #waiting > 1 then return end
        C_Timer.After(0, function()
            local all = waiting
            waiting = {}
            for _, one in ipairs(all) do Capture.Guarded(heard, one[1], one[2], one[3] or one[4] ~= S.cleared, one[5], one[6]) end
        end)
    end)
end)

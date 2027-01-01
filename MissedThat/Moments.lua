-- Fights, absences and logins: what came while the player could not look, and the one reminder after it.
local _, ns = ...
local S = ns.Store
local M = { SETTLE = 2 } -- seconds of peace before the reminder, so that a second pull does not bring it
ns.Moments = M

local fight, away
local whispers, unread, tellDue = 0, false, nil -- tellDue: at this login something runs out soon

-- One that the player has not looked at goes on, so that nothing is lost between two fights.
local function begin(kind)
    local p = S.Pending()
    if not p then whispers, unread = 0, false; S.Pending({ id = S.NextMoment(), kind = kind })
    elseif p.kind ~= kind then p.kind = "busy" end
end

-- The moment that something belongs to when it arrives now, or nil.
function M.Id() local p = (fight or away) and S.Pending(); return p and p.id or nil end
-- Notices wait in a fight and while the player is away.
function M.Paused() return fight or away or false end

-- When to remind: matter, always or never.
function M.Mode() local m = S.account.remind; return (m == "always" or m == "never") and m or "matter" end
function M.Reminds() return M.Mode() ~= "never" end

local rank = {}
for i, id in ipairs(ns.URGENCY) do rank[id] = i end

-- What the player has not seen of it, the most urgent first.
function M.Rows()
    local p = S.Pending()
    if not p then return {} end
    local rows = {}
    for i, r in ipairs((S.View({ moment = p.id, new = true }))) do
        -- What was urgent enough to show in the fight is not told again. Somebody who was away did not see it.
        local e = r.entry
        if not (p.kind == "fight" and rank[S.Urgency(e)] >= rank.high and (e.toasted or e.result == "shown")) then r.place = i; rows[#rows + 1] = r end
    end
    table.sort(rows, function(a, b)
        local x, y = rank[S.Urgency(a.entry)], rank[S.Urgency(b.entry)]
        if x ~= y then return x > y end
        return a.place < b.place
    end)
    return rows
end

-- Whether a notice is worth a reminder. A guess is not, and a line that only came by chance with the fight is not.
local function matters(e)
    local drawer, why = ns.Clues.Drawer(e)
    return S.Kept(e) ~= nil or e.type == "question" or rank[S.Urgency(e)] >= rank.high
        or drawer == "alert" and ns.Interest.Front(e) and ns.Toasts.Clear(e, why) or S.Rule(e, "toast") == true
end

-- due: what runs out within a day, told once at a login.
local function due()
    local n, first = 0, nil
    for _, one in ipairs(S.Needs()) do
        if one.expires and not S.RanOut(one) and one.expires < S.now() + 86400 then n = n + 1; first = first or one end
    end
    return n, first
end

-- { kind, count, needs, first, matters, whispers, unread }
function M.Summary()
    local p, rows, sum = S.Pending(), M.Rows(), { count = 0, needs = 0, whispers = whispers, unread = unread }
    sum.kind = p and p.kind
    for _, r in ipairs(rows) do
        sum.count = sum.count + r.count
        if S.Kept(r.entry) then sum.needs = sum.needs + 1; sum.first = sum.first or r.entry end
        sum.matters = sum.matters or matters(r.entry)
    end
    if tellDue then
        local n, first = due()
        sum.due, sum.first, sum.matters = n, sum.first or first, sum.matters or n > 0
    end
    if not sum.first and rows[1] then sum.first = rows[1].entry end
    return sum
end

-- The player looked. seen: [entry] = its number when the panel last showed it, so what came since then stays new.
-- Without it, everything is read. The next fight starts a new list.
function M.Look(seen)
    for _, r in ipairs(M.Rows()) do
        if not seen or seen[r.entry] == r.entry.seq then S.Read(r.entry) end
    end
    whispers, unread, tellDue = 0, false, nil
    if M.Rows()[1] then return end
    S.Pending(false)
    if M.Paused() then begin(fight and "fight" or "away") end
end

local turn = 0
local function settle()
    turn = turn + 1
    local mine = turn
    C_Timer.After(M.SETTLE, function()
        if mine ~= turn or M.Paused() or not S.Pending() then return end
        local sum, mode = M.Summary(), M.Mode()
        if sum.count == 0 and (sum.due or 0) == 0 then
            if whispers == 0 or mode ~= "always" then return end
        elseif mode == "never" or mode == "matter" and not sum.matters then return end
        if M.remind then M.remind(sum) end
    end)
end

-- Called for every saved notice. At a login only what is new there, or urgent, is worth a reminder.
function M.Added(e)
    if not ns.Interest.login or e.moment or M.Paused() or e.method == "libthatthat" then return end
    if e.first or rank[S.Urgency(e)] >= rank.high then begin("login"); S.Join(e, S.Pending().id) end
end

-- A notice came that may not be read, because the game protects it.
function M.Unread() if M.Paused() then unread = true end end

local function paused(was)
    if M.Paused() then
        if not was and M.hide then M.hide() end
    elseif was then settle() end
end

local function isAway()
    local is = UnitIsAFK("player")
    return not ns.Protected(is) and is == true or nil
end
function M.Login()
    if due() > 0 then tellDue = true; if not S.Pending() then begin("login") end end
    if not M.Paused() then settle() end
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_FLAGS_CHANGED", "PLAYER_ENTERING_WORLD", "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER" }) do
    frame:RegisterEvent(event)
end
frame:SetScript("OnEvent", function(_, event)
    if not S.account then return end
    local was = M.Paused()
    -- Only that a whisper came is used. Who sent it and what it says is not even looked at.
    if event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_BN_WHISPER" then if was then whispers = whispers + 1 end; return end
    if event == "PLAYER_REGEN_DISABLED" then fight = true; begin("fight"); if was and M.hide then M.hide() end
    elseif event == "PLAYER_REGEN_ENABLED" then fight = nil
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- After a reload in a fight or while away, no event tells how it started.
        local is = UnitAffectingCombat("player")
        fight, away = not ns.Protected(is) and is == true or nil, isAway()
        if M.Paused() and not was then begin(fight and "fight" or "away") end
    else away = isAway(); if away and not was then begin("away") end end
    paused(was)
end)

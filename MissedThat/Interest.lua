-- Decides what is worth showing first. It looks at how and when a line arrives, never at what its words mean.
local _, ns = ...
local S = ns.Store
-- login: addons still say what they always say after a login or reload.
-- late: some say it a little later. Then only a line that is known from logins counts as one.
local I = { login = true, loginFor = 20, late = true, lateFor = 120, keep = 30 * 86400, cap = 4000 } -- while playing, a quarter more than the cap
ns.Interest = I

local known -- [number of a kind of line] = { sessions, last session, times, last time }. The text itself is not kept.

local function hash(s)
    local h = 5381
    for i = 1, #s do h = (h * 65599 + s:byte(i)) % 4294967291 end -- stays below 2^53, where numbers are exact
    return h
end

local function whole(v) return type(v) == "number" and v >= 0 and v < 2 ^ 31 and v % 1 == 0 end

-- Forgets what is old, and what is over the limit, oldest first.
local size = 0
local function prune()
    local all, old = {}, S.now() - I.keep
    for h, k in pairs(known) do
        if k[4] > old then all[#all + 1] = h else known[h] = nil end
    end
    if #all > I.cap then table.sort(all, function(x, y) return known[x][4] > known[y][4] end) end
    for i = I.cap + 1, #all do known[all[i]] = nil end
    size = math.min(#all, I.cap)
end

function I.Load()
    local a = S.account
    a.session = (whole(a.session) and a.session or 0) + 1
    if type(a.known) ~= "table" then a.known = {} end
    known = a.known
    for h, k in pairs(known) do
        local good = type(h) == "number" and type(k) == "table"
        for i = 1, 4 do good = good and whole(k[i]) end
        if not good then known[h] = nil
        elseif k.seen ~= nil then
            good = type(k.seen) == "table" and whole(k.seen.n) and k.seen.n > 0
            for _, n in pairs(good and k.seen or {}) do good = good and whole(n) end
            if not good then k.seen = nil end
        end
    end
    prune()
end

-- Returns in how many earlier sessions this came, and how often in all.
local function meet(key)
    local h, session = hash(key), S.account.session
    local k = known[h]
    if not k then k = { 0, 0, 0, 0 }; known[h] = k; size = size + 1 end
    if k[2] ~= session then k[1], k[2] = k[1] + 1, session end
    k[3], k[4] = k[3] + 1, S.now()
    if size > I.cap * 1.25 then prune() end
    return k[1] - 1, k[3]
end

local hashes = setmetatable({}, { __mode = "k" })
-- How often lines of this kind came, and how often with each clue: { n, login, red, click, notice, or a category }. Only counts.
function I.Seen(e)
    hashes[e] = hashes[e] or hash(S.Like(e))
    local k = known[hashes[e]]
    return k and k.seen, k
end

local function count(e, clues)
    local seen, k = I.Seen(e)
    if not k then return end -- just forgotten, because the list is full
    if not seen then seen = { n = 0 }; k.seen = seen end
    local function one(clue) if clue then seen[clue] = (seen[clue] or 0) + 1 end end
    one("n"); one(I.login and "login"); one(clues.red and "red"); one(clues.click and "click"); one(clues.notice and "notice"); one(clues.topic)
end

local function sender(e) return e.addon or e.name end

-- Called for every notice that is saved, also for a repeat. keep: it waits unread in front, so it stays there.
-- Whether the player had no eyes for chat: in a fight, or away.
local function busy()
    local fight, away = UnitAffectingCombat("player"), UnitIsAFK("player")
    return not ns.Protected(fight) and fight or not ns.Protected(away) and away and true or nil
end

-- clues: from Clues.At, when the notice was captured.
function I.Note(e, keep, clues)
    e.session = S.account.session
    e.notice = clues and clues.notice or nil -- of the last one: the player can choose another output
    local sessions, often = meet(S.Like(e))
    count(e, clues or {})
    local first
    if I.login and sender(e) then
        -- What is new at a login is a line that this addon has not said at a login before.
        local logins, before = meet("login\n" .. sender(e)), meet("login\n" .. S.Like(e))
        first = logins >= 2 and before == 0 or nil
    end
    e.busy = busy() or keep and e.busy or nil
    if not keep then e.known, e.often, e.login, e.first = sessions, often, I.login or nil, first end
    local seen = I.late and not keep and I.Seen(e)
    if seen and seen.n >= 3 and (seen.login or 0) >= seen.n * ns.Clues.MOST then e.login = true end
    e.front = nil
    e.front = (keep or ns.Clues.Drawer(e) == "alert") and true or nil
end

local function money(e) return e.title:find("|T[^|]*MoneyFrame") end

-- Returns the place, and true when it is only a guess.
-- focus: in Alerts, and counted. activity: in Alerts, not counted. Else the drawer: error, reply or chat.
function I.Place(e)
    local drawer, _, guess = ns.Clues.Drawer(e)
    if drawer ~= "alert" then return drawer, guess end
    local urgency = S.Urgency(e)
    if S.Rule(e, "drawer") or S.Rule(e, "hide") == false or e.type == "question" or urgency == "high" or urgency == "emergency" then return "focus" end
    return (money(e) or e.title:find("|Hitem:", 1, true)) and "activity" or "focus", guess
end

-- Whether a notice counts when it stands alone. One line about an item is news. Several, or a sale, are a receipt.
function I.Front(e)
    local place = I.Place(e)
    return place == "focus" or place == "activity" and not money(e)
end

-- Sorts rows, newest first, into the drawers. Rows of one kind become one row with a stack.
-- What is new and what is read never share a row. The rows that came in are not changed.
function I.Fold(rows)
    local out, heads = { alert = {}, error = {}, reply = {}, chat = {} }, {}
    for _, r in ipairs(rows) do
        local e = r.entry
        local place, guess = I.Place(e)
        local key
        if r.hidden or r.nth or S.Rule(e, "group") == false then key = nil
        elseif place == "activity" then key = sender(e) and "activity\n" .. sender(e)
        else key = (place == "focus" and e.session or 0) .. "\n" .. S.Urgency(e) .. "\n" .. S.Like(e) end
        key = key and place .. tostring(r.new) .. key
        local head = key and heads[key]
        if head and (place ~= "activity" or head.low - r.at <= 60) then
            head.stack = head.stack or { head.row }
            table.insert(head.stack, r)
            head.count, head.low = head.count + r.count, r.at
        else
            head = { row = r, entry = e, at = r.at, count = r.count, new = r.new, hidden = r.hidden, nth = r.nth, place = place, guess = guess, low = r.at }
            if key then heads[key] = head end
            table.insert(out[place] or out.alert, head)
        end
    end
    for _, r in ipairs(out.alert) do
        if r.place == "activity" and not r.stack and I.Front(r.entry) then r.place = "focus" end
        r.counts = r.new and r.place == "focus" and not r.hidden
    end
    return out
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_ENTERING_WORLD") -- later ones are loading screens
    C_Timer.After(I.loginFor, function() I.login = nil; ns.Moments.Login() end)
    C_Timer.After(I.lateFor, function() I.late = nil end)
end)

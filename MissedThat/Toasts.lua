-- Shows captured lines as toasts. The player's choice wins. Without one, a rubric decides. LibThatThat draws them, in the group of their category.
local _, ns = ...
local S, I = ns.Store, ns.Interest
local T = { WAIT = 0.5, PAUSE = 300 } -- lines that come within WAIT seconds become one toast. PAUSE: see Offer.
ns.Toasts = T

-- Seconds on the screen. What is urgent stays longer. LibThatThat shows nothing for more than MOST.
local SECONDS, MOST = { very_low = 3, low = 3.75, normal = 4.5, high = 6, emergency = 7.5 }, 15
-- The player's choice in percent of these. A damaged one counts as none.
T.LEAST, T.LONGEST = 25, 200
function T.Percent()
    local p = S.account.noticeTime
    return type(p) == "number" and p >= T.LEAST and p <= T.LONGEST and p or 100
end
local function seconds(urgency) return math.min(SECONDS[urgency] * T.Percent() / 100, MOST) end

-- These places are on screen already.
local SHOWN = { raid = true, libtoast = true, libthatthat = true, popup = true, game = true }

-- Whether a toast can be offered for a notice.
function T.Can(e) return not SHOWN[e.method] and ns.OnScreen.Source() ~= nil end

-- The rubric: why a line is in Alerts, when that is reason enough for a toast. A guess never is, nor a link alone.
-- The number is how many lines of the kind must have come. Fights, group changes and wear come so often that one can be a coincidence.
local CLEAR = { you = 1, sent = 1, listed = 1, notice = 1, first = 1 }
for _, topic in ipairs(ns.Clues.TOPICS) do CLEAR[topic] = 1 end
CLEAR.combat, CLEAR.group, CLEAR.supplies = 2, 2, 2
-- An addon that uses a library for notices tells with it what is worth one. Its other lines are left to it.
local FRAMEWORK, uses = { libsink = true, libtoast = true }, {} -- uses: the addons seen with one, in this session
local function left(e, why)
    if e.method == "api" then return false end
    if FRAMEWORK[e.method] then return why ~= "notice" or not e.notice end
    return e.addon and uses[e.addon] or ns.OnScreen.Speaks(e.addon)
end
-- Whether the reason is clear, and the line came often enough for it.
function T.Clear(e, why)
    local seen = I.Seen(e)
    return CLEAR[why] ~= nil and (seen and seen.n or 1) >= CLEAR[why]
end
-- Whether the rubric wants a toast for this line, and why. A sum of money is a receipt.
function T.Auto(e)
    local drawer, why = ns.Clues.Drawer(e)
    return not S.account.noAutoToasts and drawer == "alert" and T.Clear(e, why)
        and I.Front(e) and T.Can(e) and not left(e, why), why
end
function T.On(e)
    local own = S.Rule(e, "toast")
    if own ~= nil then return own end
    return (T.Auto(e))
end

local waiting, order, running = {}, {}, nil -- [sender] = { entry, lines }. Urgent lines wait apart, because the others stay back in a fight.
local rank = {}
for i, id in ipairs(ns.URGENCY) do rank[id] = i end
local function urgent(e) return rank[S.Urgency(e)] >= rank.high end
local function wanted(e) return not S.account.noToasts and e.result ~= "shown" and not S.Hidden(e) and T.On(e) end
-- When the rubric last showed a line of this addon for this reason.
local shown = {}
local function about(e, why) return (e.addon or e.name or "") .. "\n" .. why end

local function flush()
    running = nil
    local source, rest = ns.OnScreen.Source(), {}
    for _, key in ipairs(order) do
        local one = waiting[key]
        local e = one.entry
        if not one.urgent and e.moment and ns.Moments.Reminds() then waiting[key] = nil -- the reminder after the fight covers it
        elseif (InCombatLockdown() or ns.Moments.Paused()) and not one.urgent then rest[#rest + 1] = key -- comes after the fight
        else
            waiting[key] = nil
            if source and S.Has(e) and wanted(e) then -- the player can have changed it meanwhile
                local who = e.name or e.addon or ns.L["Unknown addon"]
                local notice = { type = "line", title = ns.Literal(ns.Window.Headline(e)), category = S.Category(e), urgency = S.Urgency(e), duration = seconds(S.Urgency(e)), image = e.image,
                    detail = ns.Literal(one.lines > 1 and ns.L["%s, %d lines"]:format(who, one.lines) or who),
                    -- With this LibThatThat can show the sender's icon, and obeys its mute and highest level. Only for a certain sender.
                    origin = e.addon and e.sure == "known" and { id = e.addon, title = who } or nil }
                ns.Capture.Guarded(function()
                    local sent = source.Send(notice)
                    if sent then e.toasted = true; if one.urgent then ns.CatchUp.Call() end end
                    if sent and S.Rule(e, "toast") == nil then shown[about(e, select(2, T.Auto(e)))] = GetTime() end
                end)
            end
        end
    end
    order = rest
end
local function soon()
    if not running then running = true; C_Timer.After(T.WAIT, function() ns.Capture.Guarded(flush) end) end
end

-- Called for every line that was captured and saved.
function T.Offer(e)
    if e.addon and FRAMEWORK[e.method] then uses[e.addon] = true end
    if not wanted(e) or not T.Can(e) then return end
    local auto, why = T.Auto(e)
    local own = S.Rule(e, "toast") ~= nil
    -- At a login an addon says much at once. Only a line that the player chose itself, or that is new there, shows then.
    if I.login and not S.Chosen(e, "like", "toast") and not (auto and why == "first" and not ns.Moments.Reminds()) and not urgent(e) then return end
    if not own then
        if why == "first" and not I.login then return end -- it was new at the login, and came again
        -- What the rubric chose must not become noise: after one, the same addon and reason stay quiet for a while.
        local last = shown[about(e, why)]
        if e.method ~= "api" and last and GetTime() < last + T.PAUSE and rank[e.urgency] < rank.high then return end
    end
    local key = (e.addon or e.name or "") .. (urgent(e) and "\nurgent" or "")
    local one = waiting[key]
    if not one then one = { lines = 0, urgent = urgent(e) }; waiting[key] = one; order[#order + 1] = key end
    if one.entry and not wanted(one.entry) then one.entry, one.own = nil, nil end -- turned off while it waited
    -- A line does not replace a more urgent one, and the rubric does not replace what the player chose.
    if not one.entry or (own or not one.own) and rank[S.Urgency(e)] >= rank[S.Urgency(one.entry)] then one.entry, one.own = e, own end
    one.lines = one.lines + 1
    soon()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("PLAYER_FLAGS_CHANGED") -- back from being away
frame:SetScript("OnEvent", function() if order[1] then soon() end end)

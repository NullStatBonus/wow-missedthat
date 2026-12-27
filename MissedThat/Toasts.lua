-- Shows captured lines as toasts, only where the player turned that on. LibThatThat draws them, in the group of their category.
local _, ns = ...
local S, I = ns.Store, ns.Interest
local T = { WAIT = 0.5 } -- lines that come within this many seconds become one toast
ns.Toasts = T

-- These places are on screen already.
local SHOWN = { raid = true, libtoast = true, libthatthat = true, popup = true }

-- Whether a toast can be offered for a notice.
function T.Can(e) return not SHOWN[e.method] and ns.OnScreen.Source() ~= nil end

local waiting, order, running = {}, {}, nil -- [sender] = { entry, lines }

local function urgent(e) local u = S.Urgency(e); return u == "high" or u == "emergency" end

local function flush()
    running = nil
    local source, rest = ns.OnScreen.Source(), {}
    for _, key in ipairs(order) do
        local one = waiting[key]
        local e = one.entry
        if InCombatLockdown() and not one.urgent then rest[#rest + 1] = key -- comes after the fight
        else
            waiting[key] = nil
            if source and S.Has(e) and not S.Hidden(e) then
                local who = e.name or e.addon or ns.L["Unknown addon"]
                ns.Capture.Guarded(source.Send, { type = "line", title = ns.Window.Headline(e), category = S.Category(e), urgency = S.Urgency(e), image = e.image,
                    detail = one.lines > 1 and ns.L["%s, %d lines"]:format(who, one.lines) or who })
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
    if S.account.noToasts or S.Rule(e, "toast") ~= true or S.Hidden(e) or not T.Can(e) then return end
    -- At a login an addon says much at once. Only a line that the player chose itself shows then.
    if I.login and not S.Chosen(e, "like", "toast") and not urgent(e) then return end
    local key = e.addon or e.name or ""
    local one = waiting[key]
    if not one then one = { lines = 0 }; waiting[key] = one; order[#order + 1] = key end
    -- An urgent line is not replaced by a lesser one.
    if not one.urgent or urgent(e) then one.entry = e end
    one.lines, one.urgent = one.lines + 1, one.urgent or urgent(e)
    soon()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function() if order[1] then soon() end end)

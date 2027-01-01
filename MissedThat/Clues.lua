-- Decides which drawer a line belongs in. It looks at how and when lines of one kind arrive, never at what their words mean.
-- One arrival can be a coincidence, so each clue is counted, and counts only when most arrivals of that kind had it.
local _, ns = ...
local S, I = ns.Store, ns.Interest
local C = { MOST = 0.6, WITHIN = 0.5 } -- an addon can answer an event up to this many seconds later
ns.Clues = C

-- What the game does, by the category it stands for. Only that the event came is used, never its values.
-- Events that also come without a reason the player would know are left out, such as BAG_UPDATE and QUEST_LOG_UPDATE.
local TOPICS = { "loot", "money", "quests", "skills", "world", "group", "supplies", "combat" }
C.TOPICS = TOPICS
local EVENTS = {
    loot = { "LOOT_OPENED", "LOOT_SLOT_CLEARED", "CHAT_MSG_LOOT", "START_LOOT_ROLL" },
    money = { "MAIL_SHOW", "MAIL_INBOX_UPDATE", "MERCHANT_SHOW", "AUCTION_HOUSE_SHOW", "CHAT_MSG_MONEY" },
    quests = { "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_DETAIL", "QUEST_COMPLETE" },
    skills = { "CHAT_MSG_SKILL", "PLAYER_LEVEL_UP", "CHAT_MSG_COMBAT_FACTION_CHANGE", "TRADE_SKILL_SHOW" },
    world = { "VIGNETTE_MINIMAP_UPDATED", "ZONE_CHANGED_NEW_AREA" },
    group = { "GROUP_JOINED", "GROUP_LEFT", "GROUP_ROSTER_UPDATE", "PARTY_INVITE_REQUEST", "READY_CHECK" },
    supplies = { "UPDATE_INVENTORY_DURABILITY" },
    combat = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_DEAD" },
}

local moments = {} -- { at, clue }, oldest first
local function remember(clue)
    local now = GetTime()
    while moments[1] and moments[1][1] < now - 2 do table.remove(moments, 1) end
    local last = moments[#moments]
    if not (last and last[1] == now and last[2] == clue) then moments[#moments + 1] = { now, clue } end
end

-- Whether the mouse is over a window or button, not over the game world.
local function overWindow()
    local over = GetMouseFoci and GetMouseFoci()
    if not GetMouseFoci and GetMouseFocus then over = { GetMouseFocus() } end
    if ns.Protected(over) or type(over) ~= "table" then return end
    local first = over[1]
    return not ns.Protected(first) and first ~= nil and first ~= WorldFrame
end

local topicOf = {}
local frame = CreateFrame("Frame")
for topic, events in pairs(EVENTS) do
    for _, event in ipairs(events) do topicOf[event] = topic; pcall(frame.RegisterEvent, frame, event) end -- a client can lack one
end
pcall(frame.RegisterEvent, frame, "GLOBAL_MOUSE_UP")
frame:SetScript("OnEvent", function(_, event)
    if topicOf[event] then remember(topicOf[event]) elseif overWindow() then remember("click") end
end)

function C.Red(r, g, b)
    if ns.Protected(r) or ns.Protected(g) or ns.Protected(b) then return end
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return end
    return r >= 0.8 and g <= 0.32 and b <= 0.32
end

-- A color code that covers several words up to the end of the line. One red word is often only a value, such as "off".
local function redText(title)
    local r, g, b, words = title:match("|c%x%x(%x%x)(%x%x)(%x%x)([^|]+)|?r?$")
    return words and words:find("%S%s+%S") and C.Red(tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255)
end

-- The clues of one notice. Called on the next frame, when its text may be looked at.
function C.At(e)
    local clues = {}
    for i = #moments, 1, -1 do
        local at, clue = moments[i][1], moments[i][2]
        if at < e.at - C.WITHIN then break end
        if clue == "click" then clues.click = clues.click or at == e.at or nil
        elseif at <= e.at and not clues.topic then clues.topic = clue end
    end
    clues.notice = e.notice
    clues.red = (e.red or redText(e.title)) and true or nil
    return clues
end

local function sort(e)
    local seen = I.Seen(e)
    local function most(clue) return seen ~= nil and (seen[clue] or 0) >= seen.n * C.MOST end
    if e.type == "error" then return "error", "sent" end
    if most("red") then return "error", "red" end
    if e.type == "reply" then return "reply", "typed" end
    if e.method == "error" then return "error", "area" end
    local urgency = S.Urgency(e)
    if e.keep then return "alert", "sent" end -- it still needs the player, or did
    if e.listed then return "alert", "listed" end
    if e.type == "question" or e.method == "raid" or e.method == "libtoast" then return "alert", "shown" end
    if urgency == "high" or urgency == "emergency" then return "alert", "sent" end
    if e.type == "status" or e.type == "update" then return "chat", "sent" end
    if (e.method == "libthatthat" or e.method == "api" or e.method == "game") and urgency == "normal" then return "alert", "sent" end
    if e.method == "api" then return "chat", "sent" end
    if e.first then return "alert", "first" end
    if e.login and (not seen or most("login")) then return "chat", "login" end
    if most("notice") then return "alert", "notice" end
    for _, topic in ipairs(TOPICS) do if most(topic) then return "alert", topic end end
    if most("click") then return "reply", "click" end
    if e.title:find("|Hitem:", 1, true) or e.title:find("|Hquest:", 1, true) or e.title:find("|Hspell:", 1, true) then return "alert", "link" end
    if (e.known or 0) >= 3 and (e.often or 0) >= 10 then return "chat", "often", true end
    return "alert", "none", true
end

-- Returns the drawer, why, and true when it is only a guess.
function C.Drawer(e)
    -- An older choice to always show a line means Alerts.
    for i = 1, e.addon and 2 or 1 do
        local scope = i == 1 and "like" or "addon"
        local rule = S.Chosen(e, scope, "drawer") or S.Chosen(e, scope, "hide") == false and "alert"
        if rule then return rule, "you" end
    end
    local drawer, why, guess = sort(e)
    -- What was learned since then must not take an unread notice out of Alerts.
    if drawer ~= "alert" and e.front and S.IsNew(e) then return "alert", "waits" end
    return drawer, why, guess
end

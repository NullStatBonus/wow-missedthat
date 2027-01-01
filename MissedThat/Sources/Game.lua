-- Moments of the game itself that are easy to miss: a summon, a resurrection, mail that runs out, and auctions.
-- Nothing here answers for the player. Names of players come with some events and are not looked at.
local _, ns = ...
local L, S, Capture = ns.L, ns.Store, ns.Capture
local METHOD, ID = "game", Capture.GAME
local G = { SOON = 3 * 86400, waiting = {} } -- mail is worth a note when this much time is left
ns.Game = G

-- Each kind has its own switch on the page Sources.
G.KINDS = { { "summon", L["Summons"], L["A summon that waits for you, and how long."] }, { "resurrect", L["Resurrections"], L["Someone offers to bring you back to life, except on Hardcore."] },
    { "mail", L["Mail that runs out"], L["Learned when you open the mailbox, and only the number and the date are saved."] }, { "auction", L["Auctions"], L["Sold, won, outbid or expired, when the game tells it."] } }
local function tell(kind, notice, needs, expires)
    if S.off[METHOD .. "." .. kind] then return end
    if needs then G.waiting[notice.key] = notice; notice.saved = function(entry)
        if G.waiting[notice.key] == notice then G.waiting[notice.key] = nil end
        local old = S.FindKey(ID, entry.key, entry)
        if old then S.Remove(old) end
        if not notice.over then S.Keep(entry, "addon", expires) end
    end end
    Capture.Push(METHOD, ID, notice)
end
local function over(key)
    if G.waiting[key] then G.waiting[key].over = true; G.waiting[key] = nil end -- over before it was saved
    if S.DoneKey(ID, key) then ns.Changed() end
end
local function number(v) return not ns.Protected(v) and type(v) == "number" and v or nil end

local function summon()
    local left = C_SummonInfo and C_SummonInfo.GetSummonConfirmTimeLeft and number(C_SummonInfo.GetSummonConfirmTimeLeft())
    if left and left <= 0 then return end
    tell("summon", { title = L["A summon is waiting for you."], category = "group", type = "question", key = "summon" }, true, left and math.floor(S.now() + left))
end

local function resurrection()
    -- On Hardcore nobody comes back, so the offer would be wrong.
    if C_GameRules and C_GameRules.IsHardcoreActive and C_GameRules.IsHardcoreActive() ~= false then return end
    tell("resurrect", { title = L["Someone offers to bring you back to life."], category = "group", type = "question", key = "resurrect" }, true)
end

-- Only the days left, and whether something is inside. Not who sent it, nor its subject.
local function mail()
    local first, count = nil, 0
    for i = 1, GetInboxNumItems() do
        local money, _, days, items = select(5, GetInboxHeaderInfo(i))
        money, days, items = number(money), number(days), number(items)
        if days and days * 86400 <= G.SOON and ((money or 0) > 0 or (items or 0) > 0) then
            count = count + 1; first = math.min(first or days, days)
        end
    end
    if count == 0 then G.count = nil; return over("mail") end
    if G.count == count then return end -- the inbox reports many times, and the player can have finished this
    G.count = count
    tell("mail", { title = count == 1 and L["Mail with items or money runs out soon."] or L["%d letters with items or money run out soon."]:format(count),
        category = "money", key = "mail" }, true, math.floor(S.now() + first * 86400))
end

-- Sold, expired, outbid and won. Not what the player did just now.
local auctions = {}
for _, id in ipairs({ "AuctionWon", "AuctionOutbid", "AuctionSold", "AuctionExpired" }) do
    local kind = Enum and Enum.AuctionHouseNotification and Enum.AuctionHouseNotification[id]
    if kind then auctions[kind] = id end
end
local function auction(kind, text)
    if Capture.AnyProtected(kind, text) then return ns.Moments.Unread() end
    if auctions[kind] and type(text) == "string" then tell("auction", { title = text, category = "money" }) end
end

local EVENTS = {
    CONFIRM_SUMMON = summon, CANCEL_SUMMON = function() over("summon") end,
    PLAYER_ENTERING_WORLD = function() over("summon") end, -- the summon was taken
    RESURRECT_REQUEST = resurrection, PLAYER_ALIVE = function() over("resurrect") end, PLAYER_UNGHOST = function() over("resurrect") end,
    MAIL_INBOX_UPDATE = mail, AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION = auction,
}
local frame = CreateFrame("Frame")
for event in pairs(EVENTS) do pcall(frame.RegisterEvent, frame, event) end -- a client without an event has no such moment
frame:SetScript("OnEvent", function(_, event, ...) if S.account then Capture.Guarded(EVENTS[event], ...) end end)

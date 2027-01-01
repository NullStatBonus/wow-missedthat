-- Lines of popular addons that are worth a notice. Only data: docs/KNOWN-LINES.md explains how to add one.
-- [addon folder] = { { line, category, urgency }, ... }. {text}, {number} and {item} stand for what changes.
-- A line in another language, or with other words, is not found and is sorted like any other.
local _, ns = ...
local K = {}
ns.Known = K

K.LINES = {
    ["LootReserve"] = {
        { "LootReserve: Congratulations! {text} has awarded you {item}{text}", "loot", "normal" },
    },
    ["RXPGuides"] = {
        { "{text}: Rare Found! {text} is nearby.", "world", "normal" },
        { "{text}: Inventory is full, deleting {item}x{number}", "loot", "normal" },
    },
    ["OpenXP"] = {
        { "OpenXP: bags full, deleted {item}.", "loot", "normal" },
    },
    ["NorthernSkyRaidTools"] = {
        { "NSRT: {item} was awarded to {text}. Trade it to {text}.", "loot", "high" },
    },
    ["RCLootCouncil"] = {
        { "RCLootCouncil: Warning - The following items in your bags cannot be traded in less than {number} minutes:", "loot", "high" },
    },
    ["NovaInstanceTracker"] = {
        { "[NIT] A new instance can be entered now ({number} this hour).", "group", "normal" },
    },
    ["NaowhForever"] = {
        { "Naowh Forever: This account has used {number} of {number} instances this hour. A new instance will not let you in. The next one frees in {text}.", "group", "normal" },
        { "Naowh Forever: This account has used {number} of {number} instances this hour. {number} left before a new instance will not let you in. The next one frees in {text}.", "group", "normal" },
    },
    ["CraftersJournal"] = {
        { "Crafter's Journal: {text} reached its cap ({number}): I stopped crafting. Learn the next rank at the trainer.", "skills", "normal" },
    },
    ["Questie"] = {
        { "Questie: You picked up {item} which starts {text}!", "quests", "normal" },
        { "Questie: Automatically prevented turning in quest {text} because it would make these quests unavailable: {text}. Accept them first.", "quests", "normal" },
        { "Questie: Automatically abandoned quest {text} because accepting it would make {text} unavailable.", "quests", "normal" },
    },
    ["NovaWorldBuffs"] = {
        { "Your Darkmoon Faire buff cooldown has reset.", "world", "normal" },
        { "{text} dispelled your [{text}].", "combat", "normal" },
    },
    ["EllesmereUI"] = {
        { "EllesmereUI: Not enough gold to repair.", "supplies", "normal" },
        { "EllesmereUI: Not enough gold to restock everything.", "supplies", "normal" },
        { "EllesmereUI: Gold per Visit reached: some items were not restocked.", "supplies", "normal" },
    },
    ["Polestar"] = {
        { "Polestar: Not enough money to repair ({text}).", "supplies", "normal" },
    },
    ["AutoLayer"] = {
        { "AutoLayer: WARNING: You are in {text}, while the party leader is in {text}. You will most likely not layer correctly. You can leave the party and try to layer again.", "group", "normal" },
        { "AutoLayer: Left the group: the party leader is in {text}, while you are in {text}. On WoW Forever, layer invites only work within the same zone. You can request a layer again.", "group", "normal" },
    },
    ["FojjiCore"] = {
        { "FojjiCore: {text} started a break timer for {number}:{number}.", "group", "normal" },
        { "FojjiCore: {text} started a break timer for {number} minutes!", "group", "normal" },
    },
    ["Manners"] = {
        { "Manners: {text} has {number} training points to spend.", "skills", "low" },
    },
}

local PART = { text = ".-", number = "%d[%d.,]*", item = ".-" }
local patterns = {}
-- The whole line must fit. Returns nil for a part that we do not know.
function K.Pattern(line)
    local good = true
    local made = line:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("{(%a+)}", function(part) good = good and PART[part] ~= nil; return PART[part] end)
    return good and "^" .. made .. "$" or nil
end

-- Called on the next frame, like every look at a text. Some libraries give the line without the name of its addon.
function K.Find(addon, title)
    local lines = addon and K.LINES[addon]
    if not lines then return end
    title = strtrim(ns.Plain(title))
    for _, one in ipairs(lines) do
        local p = patterns[one]
        if not p then
            p = { K.Pattern(one[1]), K.Pattern((one[1]:gsub("^[^:{]+: ", "", 1))) }
            patterns[one] = p
        end
        if title:find(p[1]) or title:find(p[2]) then return one[2], one[3] end
    end
end

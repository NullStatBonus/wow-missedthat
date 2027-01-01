-- Rares that SilverDragon announces, through its public callback. Its own window shows them, so there is no second notice.
-- When SilverDragon also sends them to chat or another place, they are recorded there, with more words.
local _, ns = ...
local Capture, L = ns.Capture, ns.L
local ID = "SilverDragon"

local listening
Capture.Source("silverdragon", function()
    if listening then return end
    local ace = Capture.Library("AceAddon-3.0")
    local core = ace and ace:GetAddon(ID, true)
    if type(core) ~= "table" or type(core.RegisterCallback) ~= "function" or type(core.GetMobLabel) ~= "function" then return end
    listening = true
    -- Only the number of the rare is used. The source can hold the name of a player.
    core.RegisterCallback("MissedThat", "Announce", function(_, id, _, _, _, dead)
        Capture.Guarded(function()
            if Capture.AnyProtected(id, dead) or dead or ns.Store.off.api then return end
            local module = core.GetModule and core:GetModule("Announce", true)
            if module and module.db and module.db.profile and module.db.profile.sink then return end
            local name = core:GetMobLabel(id)
            if ns.Protected(name) or type(name) ~= "string" or name == UNKNOWN then return end
            Capture.Push("api", ID, { title = L["Rare enemy nearby: %s"]:format(name), category = "world", result = "shown" })
        end)
    end)
end)

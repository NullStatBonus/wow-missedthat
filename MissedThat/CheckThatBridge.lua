-- Every call to CheckThat, the in-game test runner. Without it, nothing here does anything.
-- Reports hold counts and choices only: never the text of a notice, a name, or what the player typed.
local name, ns = ...
local PHRASE = "missedthat privacy check" -- what the test plan asks players to whisper to themselves

function ns.Report(key, value)
    if CheckThat and CheckThat.Report then CheckThat.Report(name, key, value) end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, ...)
    if event ~= "PLAYER_LOGIN" then
        -- Only a whisper from the player's own character is looked at, and only for the test phrase.
        local text, from = ..., select(12, ...)
        if ns.Protected(from) or from ~= UnitGUID("player") or ns.Protected(text) then return end
        if strlower(text):find(PHRASE, 1, true) then ns.Report("whisper", true) end
        return
    end
    if not CheckThat then return end
    if CheckThat.Commands then CheckThat.Commands(name, { "/missedthat", "/mst" }) end
    if CheckThat.Entry then
        -- major*10000 + minor*100 + patch, so that a plan can compare it.
        CheckThat.Entry(name, "version", function()
            local a, b, c = tostring(C_AddOns.GetAddOnMetadata(name, "Version")):match("^(%d+)%.(%d+)%.(%d+)")
            return a and a * 10000 + b * 100 + c or 0
        end)
        -- How many saved notices hold the test phrase, hidden ones too. A plan cannot ask for other words.
        CheckThat.Entry(name, "whispers", function() return #(ns.Store.View({ search = PHRASE, hidden = true })) end)
    end
    self:RegisterEvent("CHAT_MSG_WHISPER")
    C_Timer.After(5, function() ns.Report("loaded", ns.Store.loaded) end)
end)

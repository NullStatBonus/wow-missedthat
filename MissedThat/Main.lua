local name, ns = ...

-- Many notices can come at once, so the count and the window follow at most twice a second.
local waiting
local function show()
    local sum = ns.Store.Summary()
    ns.Minimap.Refresh(sum)
    ns.Window.Refresh(sum)
    ns.Settings.Refresh()
end
function ns.Changed(now)
    if now then return show() end
    if waiting then return end
    waiting = true
    C_Timer.After(0.5, function() waiting = nil; show() end)
end

ns.NEWER = {
    account = ns.L["Your MissedThat settings come from a newer version. Nothing is recorded until you update MissedThat."],
    history = ns.L["The history of this character comes from a newer version of MissedThat. It is kept, but what is recorded now is lost when you log out or reload."],
}

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, loaded)
    if event == "PLAYER_LOGOUT" then
        if ns.Window.IsShown() then ns.Window.view.Close() end -- saves its place and what was seen
        return
    end
    if event == "PLAYER_LOGIN" then
        if ns.Store.newer then print("MissedThat: " .. ns.NEWER[ns.Store.newer]) end
        return
    end
    if loaded ~= name then return end
    self:UnregisterEvent("ADDON_LOADED")
    ns.Store.Load()
    ns.OnScreen.Join()
    ns.Store.added = ns.Changed
    ns.Minimap.Refresh()
end)
ns.Capture.Scan()

SLASH_MISSEDTHAT1, SLASH_MISSEDTHAT2 = "/missedthat", "/mst"
SlashCmdList.MISSEDTHAT = function(text)
    local word, page = strtrim(text or ""):match("^(%S*)%s*(.*)$")
    if strlower(word) == "settings" then ns.Settings.Open(page) else ns.Window.Toggle() end
end

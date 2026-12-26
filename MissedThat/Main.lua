local name, ns = ...

-- Many notices can come at once, so the count and the window follow at most twice a second.
local waiting
local function show()
    local sum = ns.Store.Summary()
    ns.Minimap.Refresh(sum)
    ns.Window.Refresh(sum)
end
function ns.Changed(now)
    if now then return show() end
    if waiting then return end
    waiting = true
    C_Timer.After(0.5, function() waiting = nil; show() end)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:SetScript("OnEvent", function(self, event, loaded)
    if event == "PLAYER_LOGOUT" then
        if ns.Window.IsShown() then ns.Window.view.Close() end -- saves its place and what was seen
        return
    end
    if loaded ~= name then return end
    self:UnregisterEvent("ADDON_LOADED")
    ns.Store.Load()
    ns.Store.added = ns.Changed
    ns.Minimap.Refresh()
end)
ns.Capture.Scan()

SLASH_MISSEDTHAT1 = "/missedthat"
SlashCmdList.MISSEDTHAT = function(text)
    if strlower(strtrim(text or "")) == "settings" then ns.Window.Show("settings") else ns.Window.Toggle() end
end

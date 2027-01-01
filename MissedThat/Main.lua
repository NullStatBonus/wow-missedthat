local name, ns = ...

-- Writes a line to chat. The chat hook leaves it out of the history while ns.saying is set.
function ns.Say(text)
    local lib = ns.LTTProvider(20, "FormatChatLine")
    local line = lib and lib.FormatChatLine(ns.L["MissedThat"], text) or "[MissedThat] " .. text
    ns.saying = true
    xpcall(function() print(line) end, geterrorhandler()) -- another addon's error must not leave it set
    ns.saying = nil
end

-- Many notices can come at once, so the count and the window follow at most twice a second.
local waiting
local function show()
    local sum = ns.Store.Summary()
    ns.Minimap.Refresh(sum)
    ns.Window.Refresh(sum)
    ns.CatchUp.Refresh()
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
        if ns.Store.newer then ns.Say(ns.NEWER[ns.Store.newer]) end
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
    word = strlower(word)
    if word == "" then ns.Window.Toggle()
    elseif word == "missed" then ns.CatchUp.Toggle()
    elseif word == "check" and page ~= "" then
        local id, good, bad, joined = ns.API.Check(page)
        if not id then ns.Say(ns.L["Nothing came from %s in this session. Is its name the name of its folder?"]:format(page))
        else ns.Say(ns.L["%s: %d notices received. Refused: %s. Registered now: %s."]:format(id, good, bad ~= "" and bad or ns.L["none"], joined and ns.L["yes"] or ns.L["no"])) end
    elseif word == "settings" then ns.Settings.Command(page)
    elseif word == "help" then for _, row in ipairs(ns.Settings.COMMANDS) do ns.Say(row[1] .. "  " .. row[2]) end
    else ns.Say(ns.L["Unknown command. Type /mst help."]) end
end

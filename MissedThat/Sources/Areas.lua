-- The places on screen that all addons share: chat windows, error text, raid warnings and pop-up questions.
local _, ns = ...
local Capture = ns.Capture

-- The client, and chat addons that draw player chat themselves, pass a chat type id after the colors. Notices do not.
local function onChat(replaced, window, text, r, g, b, id)
    if ns.saying or ns.Protected(id) or id ~= nil then return end
    Capture.Record("chat", replaced, { title = text, reply = true, window = window, red = ns.Clues.Red(r, g, b) })
end
Capture.Source("chat", function()
    for i = 1, NUM_CHAT_WINDOWS or 10 do
        local window = _G["ChatFrame" .. i]
        if window and i ~= 2 and window ~= COMBATLOG then Capture.Attach(window, "AddMessage", onChat) end
    end
end)

local function onError(replaced, _, text) Capture.Record("error", replaced, { title = text }) end
Capture.Source("error", function() Capture.Attach(UIErrorsFrame, "AddMessage", onError) end)

local function onRaid(replaced, _, text) Capture.Record("raid", replaced, { title = text }) end
Capture.Source("raid", function()
    -- Forever: every raid warning ends in this method. Era: the global function.
    if RaidWarningFrame and RaidWarningFrame.AddMessage then Capture.Attach(RaidWarningFrame, "AddMessage", onRaid)
    else Capture.Attach(_G, "RaidNotice_AddMessage", onRaid) end
end)

local function onPopup(replaced, which, a, b)
    if Capture.AnyProtected(which, a, b) then return end
    local info = type(which) == "string" and StaticPopupDialogs[which]
    local text = info and info.text
    if ns.Protected(text) then return end
    if type(text) ~= "string" then text = which end
    local ok, full = pcall(string.format, text, Capture.Plain(a) or "", Capture.Plain(b) or "")
    Capture.Record("popup", replaced, { title = ok and full or text, type = "question" })
end
Capture.Source("popup", function() Capture.Attach(_G, "StaticPopup_Show", onPopup) end)


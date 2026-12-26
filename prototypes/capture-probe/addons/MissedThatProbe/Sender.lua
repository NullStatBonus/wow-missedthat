-- Names the addon behind a call from debugstack text. Prototype: a wrong name is worse than no name.
local _, ns = ...

local LIBS = { "AceConsole-3.0", "LibSink-2.0", "LibToast-1.0" }

-- A file that belongs to an embedded or standalone library, whichever addon folder it happens to sit in. LibStub keeps
-- one copy of each library, so its folder is the addon that loaded it, not the addon that called it.
local function isLibrary(folder, rest)
    if folder:find("%-%d+%.%d+$") or folder == "Ace3" or folder:find("^!*[Ll]ibs?$") then return true end
    if rest:find("%-%d+%.%d+[/\\]") or rest:find("%-%d+%.%d+%.lua") or rest:find("LibStub") then return true end
    for part in rest:gmatch("([^/\\]+)[/\\]") do
        local p = part:lower()
        if p == "lib" or p == "libs" or p == "libraries" or p == "library" or p == "externals" or p == "embeds" then return true end
    end
    return false
end

-- Player chat reaches a chat frame through these client files. Slash commands and print use other files.
local function isChatEvent(line)
    if line:find("MessageEventHandler", 1, true) or line:find("ChatFrame_OnEvent", 1, true) then return true end
    return line:find("Blizzard_ChatFrameBase", 1, true) and
        (line:find("ChatFrameOverrides.lua", 1, true) or line:find("ChatFrameFilters.lua", 1, true)
            or (line:find("ChatFrame.lua", 1, true) and not line:find("FloatingChatFrame.lua", 1, true) and not line:find("AddMessage", 1, true))
            or line:find("FloatingChatFrame.lua", 1, true)) and true or false
end

-- Returns sender (folder or nil), kind ("addon", "game", "unknown", "chat"), confidence, and the libraries crossed.
function ns.FindSender(stack)
    local sender, other, sawGame, sawText, cut, via
    for line in stack:gmatch("[^\n]+") do
        if isChatEvent(line) then return nil, "chat" end
        local folder, rest = line:match("[/\\]AddOns[/\\]([^/\\]+)[/\\]([^%]:]*)")
        if folder then
            if folder:find("^Blizzard_") then
                sawGame = true
            elseif folder ~= "MissedThatProbe" then
                if isLibrary(folder, rest) then
                    for _, name in ipairs(LIBS) do
                        if rest:find(name, 1, true) then via = via or {}; via[name] = true end
                    end
                elseif not sender then
                    sender = folder
                elseif folder ~= sender then
                    other = true
                end
            end
        elseif line:find("^%[?string") or line:find('%[string "') then
            sawText = true
        elseif line:find("^%.%.%.") and not sender then
            cut = true
        end
    end
    if sender then return sender, "addon", (cut or other) and "likely" or "known", via end
    if sawGame and not sawText and not via and not cut then return nil, "game", nil, via end
    return nil, "unknown", "unknown", via
end

-- Names the addon behind a call from the text of debugstack. A wrong name is worse than no name.
local name, ns = ...

local LIBS = { "AceConsole-3.0", "LibSink-2.0", "LibToast-1.0" }
local FOLDERS = { lib = true, libs = true, library = true, libraries = true, externals = true, embeds = true }

-- LibStub keeps one copy of each library, so the folder of a library file is the addon that loaded it, not the sender.
local function isLibrary(folder, rest)
    if folder:find("%-%d+%.%d+$") or folder == "Ace3" or folder:find("^!*[Ll]ibs?$") then return true end
    if rest:find("%-%d+%.%d+[/\\]") or rest:find("%-%d+%.%d+%.lua") or rest:find("LibStub") then return true end
    for part in rest:gmatch("([^/\\]+)[/\\]") do
        if FOLDERS[part:lower()] then return true end
    end
    return false
end

-- Player chat reaches a chat window through these client files. Typed commands and print use other files.
local function isChatEvent(line)
    if line:find("MessageEventHandler", 1, true) or line:find("ChatFrame_OnEvent", 1, true) then return true end
    if not line:find("Blizzard_ChatFrameBase", 1, true) then return false end
    return line:find("ChatFrameOverrides.lua", 1, true) or line:find("ChatFrameFilters.lua", 1, true)
        or line:find("FloatingChatFrame.lua", 1, true)
        or line:find("ChatFrame.lua", 1, true) and not line:find("AddMessage", 1, true)
end

-- Returns { kind, addon, sure, via, typed }.
-- kind: addon, game, chat or unknown. via: the libraries on the way. typed: a command the player typed is running.
-- wrapped: another addon's function is in front of the hooked one. Its line, or the tail call it left, says nothing.
function ns.FindSender(stack, wrapped)
    local found = { kind = "unknown", sure = "unknown" }
    local other, game, text, cut
    local skip = wrapped
    for line in stack:gmatch("[^\n]+") do
        if isChatEvent(line) then return { kind = "chat" } end
        if line:find("ChatFrameEditBox.lua", 1, true) and line:find("ParseText", 1, true) then found.typed = true end
        local folder, rest = line:match("[/\\]AddOns[/\\]([^/\\]+)[/\\]([^%]:]*)")
        if folder then
            -- Who called us directly, without anything in between. Only this one may register a name.
            if folder ~= name and not found.direct then found.direct = isLibrary(folder, rest) and "" or folder end
            if folder:find("^Blizzard_") then
                game = true
            elseif folder == name then
                text, skip = nil, wrapped -- a tail call above this line is our own
            elseif skip then
                skip = nil
            else
                if isLibrary(folder, rest) then
                    text = true -- a library can speak for an addon that is not on the stack
                    for _, id in ipairs(LIBS) do
                        if rest:find(id, 1, true) then found.via = found.via or {}; found.via[id] = true end
                    end
                elseif not found.addon then
                    found.addon = folder
                elseif folder ~= found.addon then
                    other = true
                end
            end
        elseif skip and line:find("tail call", 1, true) then
            skip = nil
        elseif line:find('%[string "') or line:find("^%[?string") or line:find("tail call", 1, true) then
            text = true
        elseif line:find("^%.%.%.") and not found.addon then
            cut = true
        end
    end
    if found.addon then
        found.kind, found.sure = "addon", (cut or other) and "likely" or "known"
    elseif game and not (text or found.via or cut or wrapped and found.typed) then -- the skipped line may be a command's own
        found.kind = "game"
    end
    return found
end

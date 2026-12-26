-- Sends notices whose true sender is known: this addon.
local S = {}
_G.ProbeSender = S
local obj = setmetatable({}, { __tostring = function() return "Probe Sender" end })
S.obj = obj

function S.chat(t) DEFAULT_CHAT_FRAME:AddMessage(t) end
function S.print(t) print(t) end
function S.error(t) UIErrorsFrame:AddMessage(t, 1, 0, 0) end
function S.raid(t)
    if RaidNotice_AddMessage then RaidNotice_AddMessage(RaidWarningFrame, t, { r = 1, g = 1, b = 1 })
    else RaidWarningFrame:AddMessage(t, { r = 1, g = 1, b = 1 }) end
end
function S.popup(t)
    StaticPopupDialogs.PROBE_SENDER = { text = "%s", button1 = "OK", timeout = 0, whileDead = true, hideOnEscape = true }
    StaticPopup_Show("PROBE_SENDER", t)
end
function S.timer(t) C_Timer.After(0.1, function() DEFAULT_CHAT_FRAME:AddMessage(t) end) end
function S.deep(t, n)
    local function go(i) if i == 0 then DEFAULT_CHAT_FRAME:AddMessage(t) return 1 end return 1 + go(i - 1) end
    return go(n or 60)
end
function S.tail(t) return DEFAULT_CHAT_FRAME:AddMessage(t) end -- a tail call removes this function from the stack

function S.embed()
    local ace, sink, toast = LibStub("AceConsole-3.0", true), LibStub("LibSink-2.0", true), LibStub("LibToast-1.0", true)
    if ace then ace:Embed(obj) end
    if sink then sink:Embed(obj); S.store = {}; obj:SetSinkStorage(S.store) end
    if toast then
        toast:Embed(obj)
        if sink then obj:DefineSinkToast("Probe Sender", "Interface\\Icons\\INV_Misc_QuestionMark") end
        obj:RegisterToast("ProbeToast", function(toastObj, title, text) toastObj:SetTitle(title); toastObj:SetText(text) end)
    end
end
function S.ace(t) obj:Print(t) end
function S.acef(t) obj:Printf("%s", t) end
function S.sink(t, where) S.store.sink20OutputSink = where; obj:Pour(t, 1, 1, 1) end
function S.toast(t) obj:SpawnToast("ProbeToast", "Title", t) end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
f:SetScript("OnEvent", function() if S.onCombat then DEFAULT_CHAT_FRAME:AddMessage(S.onCombat) end end)
-- Repeats a whisper in its own words, as some addons do. MissedThat must not keep it.
f:RegisterEvent("CHAT_MSG_WHISPER")
f:HookScript("OnEvent", function(_, e, msg, who)
    if e ~= "CHAT_MSG_WHISPER" or not S.echo or (issecretvalue and (issecretvalue(msg) or issecretvalue(who))) then return end
    S.echoed = (S.echoed or 0) + 1
    if S.echo == "error" then UIErrorsFrame:AddMessage(msg, 1, 0, 0) else DEFAULT_CHAT_FRAME:AddMessage(who .. " said " .. msg) end
end)

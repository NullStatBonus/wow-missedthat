-- A second sender, to catch notices credited to the wrong addon.
local O = {}
_G.ProbeOther = O
function O.embed()
    LibStub("LibToast-1.0"):Embed(O)
    O:RegisterToast("OtherToast", function(toast, text) toast:SetText(text) end)
    O:RegisterToast("OtherEmpty", function() end)
    LibStub("LibSink-2.0"):RegisterSink("OtherSink", "Other", "Other", function(_, text)
        DEFAULT_CHAT_FRAME:AddMessage("Other shows: " .. text)
        DEFAULT_CHAT_FRAME:AddMessage("Other counted one")
    end)
end
function O.toast(t) O:SpawnToast("OtherToast", t) end
function O.empty() O:SpawnToast("OtherEmpty") end

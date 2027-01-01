-- The minimap button, with the number of new notices.
local _, ns = ...
local L, S = ns.L, ns.Store
local M = {}
ns.Minimap = M

local function position(b)
    local angle = math.rad(type(S.account.minimapAngle) == "number" and S.account.minimapAngle or 200)
    local out = Minimap:GetWidth() / 2 + 10
    b:ClearAllPoints(); b:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * out, math.sin(angle) * out)
end

local function follow(b)
    local x, y = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    if not x then return end
    S.account.minimapAngle = math.floor(math.deg(math.atan2(cy / scale - y, cx / scale - x)) % 360)
    position(b)
end

local function tip(b)
    local sum = S.Summary()
    GameTooltip:SetOwner(b, "ANCHOR_LEFT")
    GameTooltip:AddLine(L["MissedThat"])
    GameTooltip:AddLine(sum.new > 0 and L["%d new"]:format(sum.new) or L["Nothing new since you last looked"], 1, 1, 1)
    local needs = #S.Needs()
    if needs > 0 then GameTooltip:AddLine(L["Still needs you (%d)"]:format(needs), 0.96, 0.76, 0.39) end
    GameTooltip:AddLine(L["Click: open or close the history"], 0.8, 0.8, 0.8)
    GameTooltip:AddLine(L["Shift-click: what you missed, and what still needs you"], 0.8, 0.8, 0.8)
    GameTooltip:AddLine(L["Right-click: settings"], 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

local function build()
    local b = CreateFrame("Button", "MissedThatMinimapButton", Minimap)
    b:SetSize(31, 31); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    b.icon = b:CreateTexture(nil, "BACKGROUND")
    b.icon:SetSize(20, 20); b.icon:SetPoint("CENTER", 0, 1); b.icon:SetTexture(ns.ICON)
    b.icon:SetTexCoord(0.18, 0.84, 0.2, 0.86) -- the bell without its ring and name: the button has a ring of its own
    local border = b:CreateTexture(nil, "ARTWORK")
    border:SetSize(53, 53); border:SetPoint("TOPLEFT"); border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", 2, 0); b.count:SetTextColor(1, 0.55, 0.36)
    b:SetScript("OnClick", function(_, button)
        ns.Report("minimap", button == "RightButton" and "right" or "left")
        if button == "RightButton" then ns.Settings.Open() elseif IsShiftKeyDown() then ns.CatchUp.Toggle() else ns.Window.Toggle() end
    end)
    b:SetScript("OnEnter", tip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnDragStart", function() b:SetScript("OnUpdate", follow) end)
    local function stop() b:SetScript("OnUpdate", nil) end
    b:SetScript("OnDragStop", stop); b:SetScript("OnHide", stop)
    return b
end

-- For bars such as Titan Panel. They bring LibDataBroker, so we do not.
local function broker(new)
    if M.broker == nil then
        local ldb = ns.Capture.Library("LibDataBroker-1.1")
        M.broker = ldb and ldb:NewDataObject("MissedThat", { type = "data source", label = L["MissedThat"], icon = ns.ICON, text = "0",
            OnClick = function(_, button) if button == "RightButton" then ns.Settings.Open() else ns.Window.Toggle() end end }) or nil
    end
    if M.broker then M.broker.text = tostring(new) end
end

function M.Refresh(sum)
    sum = sum or S.Summary()
    ns.Capture.Guarded(broker, sum.new)
    if S.account.noMinimap then
        if M.button then M.button:Hide() end
        return
    end
    M.button = M.button or build()
    local new = (sum or S.Summary()).new
    M.button.count:SetText(new > 99 and "99+" or new > 0 and new or "")
    position(M.button); M.button:Show()
end

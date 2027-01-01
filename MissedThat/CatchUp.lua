-- The reminder after a fight or an absence, and the narrow panel with what the player missed and what still needs them.
-- prototypes/catch-up has the design.
local _, ns = ...
local L, S, M = ns.L, ns.Store, ns.Moments
local U = { WIDTH = 320, STAY = 12, SLIDE = 0.18 }
ns.CatchUp = U

local INK, DIM, GOLD, DARK = { 1, 0.94, 0.81 }, { 0.77, 0.75, 0.7 }, { 0.96, 0.76, 0.39 }, { 0.07, 0.085, 0.1 }
local BAR = { very_low = { 0.45, 0.48, 0.53 }, low = { 0.35, 0.66, 0.9 }, normal = { 0.89, 0.9, 0.92 }, high = { 0.94, 0.63, 0.19 }, emergency = { 1, 0.29, 0.26 } }
local LEVEL = { high = L["HIGH"], emergency = L["URGENT"] } -- in words, so that the color is not needed
local KIND = { fight = L["During the fight"], away = L["While you were away"], login = L["Since you logged in"], busy = L["While you were busy"] }
-- One and several, for each kind.
local SAID = { fight = { L["1 notice during the fight."], L["%d notices during the fight."] }, away = { L["1 notice while you were away."], L["%d notices while you were away."] },
    login = { L["1 notice since you logged in."], L["%d notices since you logged in."] }, busy = { L["1 notice while you were busy."], L["%d notices while you were busy."] } }

local lib, panel, list, parts, reminder, probe
local seen = {} -- [entry] = its number when the panel last showed it
local HEAD, FOOT, EDGE = 42, 46, 12

local function count(n, one, many) return n == 1 and one or many:format(n) end
local function text(parent, font, color)
    local s = parent:CreateFontString(nil, "OVERLAY", font)
    s:SetJustifyH("LEFT"); s:SetJustifyV("TOP"); s:SetTextColor(unpack(color)); return s
end
local function place(r, x, y, w, h) r:ClearAllPoints(); r:SetPoint("TOPLEFT", x, -y); if w then r:SetWidth(math.max(1, w)) end; if h then r:SetHeight(math.max(1, h)) end end
local function left() return S.account.panelSide == "left" end

-- How long something still has.
function U.Left(n)
    if not n.expires then return end
    local s = n.expires - S.now()
    if s <= 0 then return L["Ran out"] end
    if s < 60 then return L["Less than 1 min left"] end
    if s < 3600 then return L["%d min left"]:format(s / 60) end
    if s < 86400 then return L["%d h %d min left"]:format(s / 3600, s % 3600 / 60) end
    return L["%d d %d h left"]:format(s / 86400, s % 86400 / 3600)
end

local function who(e) return e.name or e.addon or L["Unknown addon"] end
local function under(row)
    local e = row.need or row.row.entry
    local level, time = LEVEL[S.Urgency(e)], row.need and U.Left(e)
    return (level and level .. " · " or "") .. (time and time .. " · " or "") .. who(e)
end
local function titleOf(row)
    local e = row.need or row.row.entry
    return ns.Literal(ns.Window.Headline(e)) .. (row.row and row.row.count > 1 and " (" .. row.row.count .. ")" or "")
end
local function high(s, font, words, width)
    s:SetFontObject(font); s:SetWidth(width); s:SetText(words)
    return math.ceil(s:GetStringHeight())
end
local function tall(row, width)
    if row.kind == "head" then return 24 end
    if row.kind == "note" then return high(probe, "GameFontHighlightSmall", row.text, width - 24) + 16 end
    local t = high(probe, "GameFontHighlight", titleOf(row), width - 54)
    return 9 + t + 3 + high(probe, "GameFontHighlightSmall", under(row), width - 54) + 6 + 24 + 9
end

local function control(parent, title, run, width)
    return assert(lib.NewControl(parent, { kind = "button", title = title, width = width or 70, minWidth = 40, emphasis = "secondary", run = run }))
end
local function wide(title) probe:SetFontObject("GameFontHighlight"); probe:SetWidth(0); probe:SetText(title); return math.ceil(probe:GetUnboundedStringWidth()) + 26 end

local acts = {
    open = function(row) ns.API.Open(row.need) end,
    done = function(row)
        S.Done(row.need.nr, "player"); ns.Report("panel.done", true)
        -- The history has nothing left to undo.
        local undo = ns.Window.undo
        if undo and undo.todo and not S.Kept(undo.todo) then ns.Window.undo = nil end
    end,
    keep = function(row) if not S.Keep(row.row.entry, "player") then ns.Say(L["The list is full. Finish something first."]) else S.Read(row.row.entry) end end,
    dismiss = function(row) S.Read(row.row.entry) end,
}
local function act(b, id)
    local row = b.boundRow
    if not row then return end
    acts[id](row)
    ns.Changed(true)
end

local function draw(b, row, width)
    local m = b.missedThat
    if not m then
        m = { back = b:CreateTexture(nil, "ARTWORK", nil, -8), bar = b:CreateTexture(nil, "ARTWORK"), pic = b:CreateTexture(nil, "ARTWORK"), letter = b:CreateFontString(nil, "OVERLAY", "GameFontNormal"),
            title = text(b, "GameFontHighlight", INK), under = text(b, "GameFontHighlightSmall", DIM), head = text(b, "GameFontNormalSmall", GOLD), buttons = {} }
        m.back:SetAllPoints()
        for id, title in pairs({ open = L["Open"], done = L["Done"], keep = L["To do"], dismiss = L["Dismiss"] }) do
            m.buttons[id] = control(b, title, function() act(b, id) end); m.buttons[id].wide = wide(title)
        end
        b.missedThat = m
    end
    for _, r in pairs(m) do if r.Hide then r:Hide() end end
    for _, c in pairs(m.buttons) do c.frame:Hide() end
    if row.kind ~= "item" then
        local s = row.kind == "head" and m.head or m.under
        if row.kind == "head" then m.back:SetColorTexture(DARK[1], DARK[2], DARK[3], 1); m.back:Show() end
        s:SetText(row.text); place(s, 12, row.kind == "head" and 6 or 8, width - 24); s:Show()
        return
    end
    local e = row.need or row.row.entry
    local level = S.Urgency(e)
    m.bar:SetColorTexture(unpack(row.need and GOLD or BAR[level])); place(m.bar, 1, 4, LEVEL[level] and 6 or 3, tall(row, width) - 9); m.bar:Show()
    local icon = ns.Window.Icon(e)
    m.pic:SetTexCoord(0, 1, 0, 1)
    if icon then m.pic:SetTexture(icon); m.pic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    else m.pic:SetColorTexture(0.2, 0.25, 0.3, 1); m.letter:SetText(who(e):match("[%z\1-\127\194-\244][\128-\191]*") or "?"); m.letter:Show() end
    place(m.pic, 13, 10, 24, 24); m.pic:Show(); m.letter:ClearAllPoints(); m.letter:SetPoint("CENTER", m.pic)
    place(m.title, 46, 9, width - 54); m.title:SetText(titleOf(row)); m.title:Show()
    local y = 9 + math.ceil(m.title:GetStringHeight()) + 3
    place(m.under, 46, y, width - 54); m.under:SetText(under(row)); m.under:Show()
    y = y + math.ceil(m.under:GetStringHeight()) + 6
    local x = 46
    for _, id in ipairs(row.need and { ns.API.CanOpen(e) and not S.RanOut(e) and "open" or false, "done" } or { "keep", "dismiss" }) do
        local c = m.buttons[id]
        if c then c.Refresh(c.wide); place(c.frame, x, y); c.frame:Show(); x = x + c.wide + 6 end
    end
end

function U.Rows()
    -- keep: puts it on the To do list.
    local out, needs, sum = {}, S.Needs(), M.Summary()
    local function item(id, t) t.id, t.kind = id, "item"; out[#out + 1] = t end
    if needs[1] then
        if sum.kind then out[1] = { id = "needs", kind = "head", text = L["To do (%d)"]:format(#needs) } end -- else the title says it
        for _, n in ipairs(needs) do item("need" .. n.nr, { need = n }) end
    end
    local head
    for _, r in ipairs(M.Rows()) do
        if not S.Kept(r.entry) then
            if not head then head = true; out[#out + 1] = { id = "missed", kind = "head", text = L["You missed"] } end
            item("entry" .. r.entry.seq, { row = r })
        end
    end
    local function note(id, said) out[#out + 1] = { id = id, kind = "note", text = said } end
    if sum.whispers > 0 then note("whispers", count(sum.whispers, L["1 whisper came in. Read it in your chat."], L["%d whispers came in. Read them in your chat."])) end
    if sum.unread then note("unread", L["The game did not let addons read some messages. They are missing here."]) end
    if not out[1] then note("none", L["Nothing left here. To add something, open the history and press To do beside a notice."]) end
    return out, head or sum.whispers > 0 or sum.unread, sum.kind
end

local function anchor(x)
    panel.frame:ClearAllPoints()
    local side = left() and "LEFT" or "RIGHT"
    panel.frame:SetPoint(side, UIParent, side, (left() and -1 or 1) * x, 0)
end

function U.Refresh()
    if not U.IsShown() then return end
    local rows, some, kind = U.Rows()
    wipe(seen)
    for _, row in ipairs(rows) do if row.row then seen[row.row.entry] = row.row.entry.seq end end
    parts.title:SetText(KIND[kind] or L["To do"])
    local total = 0
    for _, row in ipairs(rows) do total = total + tall(row, U.WIDTH - 30) + 1 end
    local most = math.max(220, UIParent:GetHeight() * 0.66)
    local height = math.min(most, math.max(180, total + HEAD + FOOT + 4))
    panel.frame:SetSize(U.WIDTH, height)
    place(list.frame, 1, HEAD)
    assert(list.Render(rows, U.WIDTH - 2, height - HEAD - FOOT, list.scroll:GetVerticalScroll()))
    local half = (U.WIDTH - 2 * EDGE - 8) / 2
    parts.clear.Refresh(half); place(parts.clear.frame, EDGE, height - FOOT + 8); parts.clear.frame:SetShown(some and true or false)
    parts.all.Refresh(half); place(parts.all.frame, EDGE + half + 8, height - FOOT + 8)
end

local function build()
    if panel then return true end
    local why
    lib, why = ns.LTTProvider(20, "NewPanel", "NewList", "NewControl")
    if not lib then ns.Say(L["The window cannot open: %s"]:format(tostring(why))); return end
    panel = { frame = assert(lib.NewPanel(UIParent, nil, ns.Settings.Dress({}).style)) }
    local f = panel.frame
    f:Hide(); f:SetFrameStrata("HIGH"); f:SetClampedToScreen(false); f:EnableMouse(true)
    probe = text(f, "GameFontHighlight", INK); probe:SetPoint("TOPLEFT"); probe:SetAlpha(0)
    parts = { title = text(f, "GameFontNormalLarge", GOLD) }
    place(parts.title, EDGE, 13, U.WIDTH - 60)
    local cross = lib.NewGlyphButton and lib.NewGlyphButton(f, { glyph = "close", title = CLOSE, run = function() U.Close() end })
    parts.close = cross or CreateFrame("Button", nil, f, "UIPanelCloseButton")
    parts.close:SetPoint("TOPRIGHT", -8, -8)
    if not cross then parts.close:SetScript("OnClick", function() U.Close() end) end
    list = assert(lib.NewList(f, { measure = function(row, w) return tall(row, w or U.WIDTH - 30) end, bind = draw }))
    -- Clear all leaves the history and what was kept.
    parts.clear = control(f, L["Clear all"], function() M.Look(seen); ns.Report("panel.clear", true); ns.Changed(true) end, U.WIDTH / 2 - EDGE - 4)
    parts.all = control(f, L["See all in history"], function()
        local p = S.Pending()
        U.Hide(); ns.Window.Show(); if p then ns.Window.Find({ moment = p.id }) end
    end, U.WIDTH / 2 - EDGE - 4)
    -- Escape closes it, as it closes the windows of the game.
    _G.MissedThatCatchUp = f
    tinsert(UISpecialFrames, "MissedThatCatchUp")
    f:SetScript("OnHide", function() f:SetScript("OnUpdate", nil); if not U.hiding then M.Look(seen); ns.Changed() end end)
    return true
end

function U.IsShown() return panel ~= nil and panel.frame:IsShown() end
-- Takes it away, and leaves the notices new. Closing it says that the player looked.
function U.Hide()
    U.hiding = true
    if panel then panel.frame:Hide() end
    if reminder then reminder:Hide() end
    U.hiding = nil
end
function U.Close() if panel then panel.frame:Hide() end end

-- Only from a click or a command. It never opens by itself.
function U.Open()
    if not build() or U.IsShown() then return end
    if reminder then reminder:Hide() end
    local f, at = panel.frame, 0
    anchor(U.WIDTH); f:Show(); U.Refresh()
    f:SetScript("OnUpdate", function(_, passed)
        at = math.min(U.SLIDE, at + passed)
        anchor(U.WIDTH * (1 - at / U.SLIDE))
        if at >= U.SLIDE then f:SetScript("OnUpdate", nil) end
    end)
    ns.Report("panel", "open")
end
function U.Toggle() if U.IsShown() then U.Close() else U.Open() end end

-- What the reminder says: the number, and the notice that matters most.
function U.Say(sum)
    local said = {}
    if sum.count > 0 then said[1] = count(sum.count, unpack(SAID[sum.kind] or SAID.busy)) end
    if sum.needs > 0 then said[#said + 1] = count(sum.needs, L["1 is on your To do list."], L["%d are on your To do list."]) end
    if (sum.due or 0) > 0 then said[#said + 1] = count(sum.due, L["1 thing runs out within a day."], L["%d things run out within a day."]) end
    if not said[1] then said[1] = count(sum.whispers, L["1 whisper came in."], L["%d whispers came in."]) end
    return table.concat(said, " "), sum.first and ns.Literal(ns.Window.Headline(sum.first)) or ""
end

local function buildReminder()
    lib = ns.LTTProvider(20, "NewPanel", "NewList", "NewControl")
    if not lib then return end
    local p = assert(lib.NewPanel(UIParent, nil, ns.Settings.Dress({}).style))
    p:Hide(); p:SetFrameStrata("HIGH"); p:EnableMouse(true)
    local b = CreateFrame("Button", nil, p)
    b:SetAllPoints(); b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    p.bar, p.title, p.about, p.go = b:CreateTexture(nil, "ARTWORK"), text(b, "GameFontHighlight", INK), text(b, "GameFontHighlightSmall", DIM), text(b, "GameFontNormalSmall", GOLD)
    p.go:SetText(L["Open catch-up"]); p.about:SetMaxLines(2)
    b:SetScript("OnClick", function(_, button)
        p:Hide(); ns.Report("reminder", button == "RightButton" and "closed" or "opened")
        if button ~= "RightButton" then U.Open() end
    end)
    b:SetScript("OnEnter", function()
        GameTooltip:SetOwner(b, left() and "ANCHOR_RIGHT" or "ANCHOR_LEFT"); GameTooltip:SetText(L["Click to see them. Right-click to close."]); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p.button = b
    return p
end

local shown = 0
function U.Remind(sum)
    if U.IsShown() then return U.Refresh() end
    reminder = reminder or buildReminder()
    if not reminder then return end
    local p, width = reminder, 280
    local title, about = U.Say(sum)
    p.title:SetText(title); p.about:SetText(about)
    place(p.title, 16, 10, width - 28)
    local y = 10 + math.ceil(p.title:GetStringHeight()) + 4
    place(p.about, 16, y, width - 28); p.about:SetShown(about ~= "")
    if about ~= "" then y = y + math.ceil(p.about:GetStringHeight()) + 5 end
    place(p.go, 16, y, width - 28); y = y + math.ceil(p.go:GetStringHeight()) + 10
    p:SetSize(width, y)
    p.bar:SetColorTexture(unpack(sum.needs > 0 and GOLD or BAR[sum.first and S.Urgency(sum.first) or "normal"])); place(p.bar, 1, 1, 5, y - 2)
    p:ClearAllPoints()
    local side = left() and "LEFT" or "RIGHT"
    p:SetPoint(side, UIParent, side, left() and 8 or -8, 120)
    p:Show(); ns.Report("reminder", "shown")
    U.Call()
    shown = shown + 1
    local mine = shown
    local function away()
        if mine ~= shown or not p:IsShown() or S.account.remindStay then return end
        if p:IsMouseOver() then return C_Timer.After(1, away) end
        p:Hide()
    end
    C_Timer.After(U.STAY * ns.Toasts.Percent() / 100, away)
end

-- A sound and the taskbar, once for everything that comes together. Both are off until the player turns them on.
local called
function U.Call()
    local now = GetTime()
    if called and now < called + 5 then return end
    called = now
    if S.account.remindSound then PlaySound(SOUNDKIT and SOUNDKIT.TELL_MESSAGE or 3081) end
    if S.account.remindFlash and FlashClientIcon then FlashClientIcon() end
end

-- The rows of the page "On screen".
function U.Items()
    local function check(key, title, help) return { kind = "check", fieldKey = "remind." .. key, title = title, help = help,
        visible = M.Reminds, get = function() return S.account[key] == true end, set = function(on) S.account[key] = on or nil; return true end } end
    return {
        { heading = L["After a fight"] },
        { description = L["Notices wait while you fight or are away. Then one reminder opens a panel with what you missed. Urgent ones still show at once."] },
        { kind = "choice", fieldKey = "remind", title = L["Remind me"], get = M.Mode, set = function(id) S.account.remind = id ~= "matter" and id or nil; ns.Settings.window.Refresh(); return true end,
            choices = { { id = "matter", title = L["When something matters"] }, { id = "always", title = L["Always"] }, { id = "never", title = L["Never"] } } },
        { kind = "choice", fieldKey = "remind.side", title = L["Side of the screen"], get = function() return left() and "left" or "right" end, set = function(id) S.account.panelSide = id == "left" and id or nil; return true end,
            choices = { { id = "right", title = L["Right"] }, { id = "left", title = L["Left"] } } },
        check("remindStay", L["Keep the reminder until I click it"]),
        check("remindSound", L["Play a sound"], L["One sound for a reminder or an urgent notice, never one for each."]),
        check("remindFlash", L["Flash the taskbar"], L["Only while the game is in the background."]),
    }
end

M.remind, M.hide = U.Remind, U.Hide

-- For tests.
function U.Parts() return { panel = panel, list = list, parts = parts, reminder = reminder } end

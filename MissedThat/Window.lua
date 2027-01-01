-- The history window. LibThatThat draws it. This file decides what it says.
local _, ns = ...
local L, S, I = ns.L, ns.Store, ns.Interest
local W = { at = "alert", by = "time", filter = {}, shut = {}, spread = setmetatable({}, { __mode = "k" }), scope = "addon" }
ns.Window = W

local URGENCY = { very_low = L["Very low"], low = L["Low"], normal = L["Normal"], high = L["High"], emergency = L["Emergency"] }
local TYPE = { event = L["Event"], question = L["Question"], error = L["Error"], status = L["Addon status"],
    update = L["Update available"], reply = L["Command reply"] }
local CATEGORY = { combat = L["Combat"], group = L["Group"], loot = L["Loot"], money = L["Sales and money"], quests = L["Quests"],
    world = L["Rares and world events"], skills = L["Skills and reputation"], supplies = L["Supplies and cooldowns"],
    addons = L["Addon messages"], other = L["Other"] }
local SOURCES = {
    { "chat", L["Chat lines"], L["Lines that addons print to chat, never player chat or whispers."] },
    { "popup", L["Pop-up questions"], L["Windows from addons that ask you something."] },
    { "aceconsole", L["AceConsole messages"], L["Chat lines that many addons send through a shared library."] },
    { "error", L["Error text"], L["Short lines near the top of the screen."] },
    { "raid", L["Raid warnings"], L["Large text in the middle of the screen."] },
    { "libsink", L["LibSink messages"], L["Messages from addons that let you choose where text appears."] },
    { "libtoast", L["LibToast messages"], L["Small windows that some addons show in a corner."] },
    { "api", L["Addons that work with MissedThat"], L["Notices that addons send straight to MissedThat."] },
    { "libthatthat", L["LibThatThat notices"], L["Notices that addons send through a shared library, also those that were not shown."] },
    { "game", L["Moments of the game"], L["A summon, a resurrection, mail that runs out and auctions that ended."] },
}
local RESULT = { shown = L["It was shown on screen."], waited = L["It waited to be shown."], skipped = L["It was not shown: there was no room."],
    muted = L["It was not shown: you muted it."], cancelled = L["It was withdrawn before it was shown."] }
W.SOURCES, W.CATEGORY, W.URGENCY = SOURCES, CATEGORY, URGENCY
local METHOD = {}
for _, source in ipairs(SOURCES) do METHOD[source[1]] = source[2] end

local DRAWER = { alert = L["Alerts"], error = L["Errors"], reply = L["Replies"], chat = L["Chatter"] }
local ABOUT = { alert = L["Something happened, or needs you."], error = L["An addon could not do something."],
    reply = L["You typed or clicked something just before."], chat = L["Addons about themselves, and routine lines."],
    guess = L["No clear clue. Move one, and lines like it follow."] }
local WHY = {
    you = L["You put it here."], typed = L["You typed a command just before."], click = L["It comes right after a click on a window."],
    sent = L["The addon says so itself."], listed = L["It is on the list of lines that players should not miss."], notice = L["The addon sent it as a notice, and it shows only in chat."], shown = L["The addon asked, warned or opened a small window."],
    red = L["It comes in the error color."], area = L["It came as short error text."],
    first = L["This addon has not said this at a login before."], login = L["It comes right after you log in."],
    loot = L["It comes when you loot."], money = L["It comes when you trade, or open your mail."], quests = L["It comes when a quest changes."],
    skills = L["It comes when a skill, level or reputation changes."], world = L["It comes when you enter an area, or the minimap shows something."],
    group = L["It comes when your group changes."], supplies = L["It comes when your gear wears down."], combat = L["It comes when a fight starts or ends."],
    waits = L["It was in Alerts, and you have not looked yet."], link = L["It names an item, a quest or a spell."], often = L["It comes very often."], none = L["No clear clue, so it stays where you see it."],
}
-- Why a notice is where it is. where: say also where that is.
local function reason(e, where)
    local drawer, why, guess = ns.Clues.Drawer(e)
    return (where and L["In %s."]:format(DRAWER[drawer]) .. " " or "") .. (guess and L["Guess."] .. " " or "") .. WHY[why]
end

local LEVEL = { high = L["HIGH"], emergency = L["URGENT"] } -- in words, so that the color is not needed
local BAR = { very_low = { 0.45, 0.48, 0.53 }, low = { 0.35, 0.66, 0.9 }, normal = { 0.89, 0.9, 0.92 },
    high = { 0.94, 0.63, 0.19 }, emergency = { 1, 0.29, 0.26 } }
local INK, DIM, GOLD, NEW = { 1, 0.94, 0.81 }, { 0.77, 0.75, 0.7 }, { 0.96, 0.76, 0.39 }, { 1, 0.89, 0.63 }
local ROW, HEAD, RAIL = 62, 28, 150

local lib, view, main, area, rail, list, drawer, menu, probe
local openMove, setToast
local tools, foot, rule, text = {}, {}, {}, {}

-- LibThatThat applies the player's opacity to its own controls. These are ours: [region] = the choice it follows.
local ours, look = {}, nil
local function paint(region) region:SetAlpha(look[ours[region]] or 1) end
local function mine(region, key)
    look = look or ns.Settings.Look() or {}
    ours[region] = key; paint(region)
    return region
end
-- A new text color also sets the opacity back.
local function ink(s, color) s:SetTextColor(unpack(color)); paint(s) end
function W.Paint(new)
    look = new or {}
    for region in pairs(ours) do paint(region) end
end
local function label(parent, font, color)
    local s = mine(parent:CreateFontString(nil, "OVERLAY", font), "textOpacity")
    s:SetJustifyH("LEFT"); ink(s, color)
    return s
end
local function place(region, x, y, width, height)
    region:ClearAllPoints(); region:SetPoint("TOPLEFT", x, -y)
    if width then region:SetWidth(math.max(1, width)) end
    if height then region:SetHeight(math.max(1, height)) end
end
local function control(parent, options) return assert(lib.NewControl(parent, options)) end
local function put(c, x, y, width) c.Refresh(width); place(c.frame, x, y); c.frame:Show() end
-- How wide a button must be for a translated text.
local function wide(title, extra, most)
    probe:SetText(title)
    return math.min(most or 400, math.ceil(probe:GetStringWidth()) + extra)
end

local function nameOf(e) return e.name or e.addon or L["Unknown addon"] end
local function categoryOf(e) local id = S.Category(e); return CATEGORY[id] or id end
local function when(at)
    local ago = math.max(0, S.now() - at)
    if ago < 60 then return L["now"] end
    if ago < 3600 then return L["%d min ago"]:format(ago / 60) end
    if ago < 86400 then return L["%d h ago"]:format(ago / 3600) end
    return L["%d d ago"]:format(ago / 86400)
end
local function exact(at) return date(L["%Y-%m-%d %H:%M:%S"], at) end

-- The list -------------------------------------------------------------------------------------------------

-- Every open refresh asks for these, so the icon of an addon is looked up once.
local icons = {}
local function iconOf(e)
    if e.image then return e.image end
    if not e.addon then return end
    if icons[e.addon] == nil then icons[e.addon] = C_AddOns.GetAddOnMetadata(e.addon, "IconTexture") or false end
    return icons[e.addon] or nil
end

local function regions(b)
    local m = b.missedThat
    if m then return m end
    m = { back = b:CreateTexture(nil, "ARTWORK", nil, -8), tile = b:CreateTexture(nil, "ARTWORK"), bar = b:CreateTexture(nil, "ARTWORK"), pic = b:CreateTexture(nil, "ARTWORK"),
        dot = b:CreateTexture(nil, "OVERLAY"), letter = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"),
        title = label(b, "GameFontHighlight", INK), detail = label(b, "GameFontHighlightSmall", DIM), why = label(b, "GameFontHighlightSmall", DIM),
        who = label(b, "GameFontHighlightSmall", DIM), at = label(b, "GameFontHighlightSmall", DIM) }
    b.fold = lib.NewGlyph and assert(lib.NewGlyph(b, "chevron-down", 16)) or nil
    m.fold = b.fold and b.fold.frame
    for _, r in ipairs({ m.pic, m.tile, m.letter, m.fold }) do mine(r, "iconOpacity") end
    m.back:SetAllPoints(); m.dot:SetSize(7, 7); m.dot:SetColorTexture(1, 0.54, 0.36, 1)
    for _, s in ipairs({ m.title, m.detail, m.why, m.who, m.at }) do s:SetWordWrap(false); s:SetMaxLines(1) end
    -- Over the time only. A click still reaches the row.
    m.hover = CreateFrame("Frame", nil, b)
    m.hover:SetAllPoints(m.at); m.hover:SetMouseClickEnabled(false); m.hover:SetMouseMotionEnabled(true)
    m.hover:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT"); GameTooltip:SetText(exact(self.when)); GameTooltip:Show()
    end)
    m.hover:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    b.move = control(b, { kind = "button", title = L["Move"], width = 60, minWidth = 40, emphasis = "secondary",
        run = function() openMove(b.move.frame, b.boundRow.row.entry, "like") end })
    b.toast = control(b, { kind = "button", title = L["Notice off"], width = 80, minWidth = 40, emphasis = "secondary",
        run = function() local e = b.boundRow.row.entry; setToast(e, "like", not ns.Toasts.On(e)) end })
    b.todo = control(b, { kind = "button", title = L["To do"], width = 60, minWidth = 40, emphasis = "secondary", run = function() W.Todo(b.boundRow.row.entry) end })
    b.missedThat = m
    return m
end

-- The sender stands beside the title, so "Addon: text" and "[Addon] text" need not say it again. The details show the whole line.
local function bare(s) return (strlower(s):gsub("[%s%p]", "")) end
local function headline(e)
    local s = ns.Plain(e.title)
    if not e.addon then return s end
    local said, rest = s:match("^%[(.-)%]:?%s+(%S.*)$")
    if not said then said, rest = s:match("^([^:]+):%s+(%S.*)$") end
    said = said and bare(said) or ""
    if #said >= 3 and (said == bare(nameOf(e)) or bare(e.addon):sub(1, #said) == said) then return rest end
    return s
end

W.Headline, W.Icon = headline, iconOf

-- Only what counts is marked as new.
local function marked(r)
    if r.place then return r.counts end
    return r.new and not r.hidden and W.front[r.entry]
end

-- Puts a notice on the To do list, or takes it off. The line at the bottom says which one, and can undo it.
function W.Todo(e)
    local n = S.Kept(e)
    if n then S.Done(n.nr, "player") elseif not S.Keep(e, "player") then return ns.Say(L["The list is full. Finish something first."]) end
    W.undo = { todo = e, said = (n and L["Done: %s"] or L["Added to To do: %s"]):format(ns.Literal(headline(e))), run = function()
        local now = S.Kept(e)
        if n and not now then S.Keep(e, "player") elseif now and not n then S.Done(now.nr, "player") end
    end }
    ns.Report("keep", not n)
    ns.Changed(true)
end

local function drawRow(b, row, width)
    local m = regions(b)
    for _, region in pairs(m) do region:Hide() end
    b.move.frame:Hide(); b.toast.frame:Hide(); b.todo.frame:Hide()
    ink(m.title, INK)
    if row.kind ~= "notice" then
        m.back:SetColorTexture(0.07, 0.085, 0.1, 1); m.back:Show()
        ink(m.title, GOLD); m.title:SetText(row.text); m.title:Show()
        if row.kind == "group" and m.fold then
            b.fold.Set(row.shut and "chevron-right" or "chevron-down"); place(m.fold, 8, 6); m.fold:Show()
        elseif row.kind == "group" then
            m.pic:SetTexture(row.shut and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
            m.pic:SetTexCoord(0, 1, 0, 1); place(m.pic, 8, 6, 16, 16); m.pic:Show()
        else
            b:EnableMouse(false)
        end
        place(m.title, row.kind == "group" and 30 or 10, 7, width - 40, 14)
        return
    end
    local r, e = row.row, row.row.entry
    local urgency = S.Urgency(e)
    m.bar:SetColorTexture(unpack(BAR[urgency]))
    place(m.bar, 1, 1, (urgency == "high" or urgency == "emergency") and 5 or 3, ROW - 3); m.bar:Show()
    -- The lines of an opened group have a smaller icon than the row above them.
    local pic, inset, size = iconOf(e), row.part and 5 or 0, row.part and 20 or 30
    if pic then
        m.pic:SetTexture(pic); m.pic:SetTexCoord(0.07, 0.93, 0.07, 0.93); place(m.pic, 12 + inset, 7 + inset, size, size); m.pic:Show()
    else
        m.tile:SetColorTexture(0.2, 0.25, 0.3, 1); place(m.tile, 12 + inset, 7 + inset, size, size); m.tile:Show()
        m.letter:SetText(e.addon and nameOf(e):match("[%z\1-\127\194-\244][\128-\191]*") or "?")
        m.letter:ClearAllPoints(); m.letter:SetPoint("CENTER", m.tile); m.letter:Show()
    end
    local side = wide(L["Move"], 26, 120)
    -- A narrow list has these only in the details.
    local todo = width >= 420 and math.max(wide(L["To do"], 26, 120), wide(L["Done"], 26, 120)) or 0
    local ring = width >= 520 and ns.Toasts.Can(e) and math.max(wide(L["Notice on"], 26, 120), wide(L["Notice off"], 26, 120)) or 0
    local x, room = 50, width - 50 - side - 16 - (ring > 0 and ring + 6 or 0) - (todo > 0 and todo + 6 or 0)
    local new, receipt = marked(r) and not row.part, r.stack and r.place == "activity"
    if new then place(m.dot, x, 10); m.dot:Show(); ink(m.title, NEW) end
    inset = new and 13 or 0
    m.title:SetText(ns.Literal(headline(e)) .. (r.count > 1 and not receipt and "  |cffc4bfb3x" .. r.count .. "|r" or ""))
    place(m.title, x + inset, 7, room - inset, 14); m.title:Show()
    local function follow(s, said, left)
        s:SetText(said)
        local w = math.max(1, math.min(math.ceil(s:GetUnboundedStringWidth() * 1.1) + 8, x + room - left))
        place(s, left, 25, w, 12); s:SetShown(left < x + room)
        return left + w + 5
    end
    local detail = receipt and L["%d lines together"]:format(r.count) or e.detail and ns.Literal(ns.Plain(e.detail)) or ""
    follow(m.detail, detail, follow(m.at, when(r.at), follow(m.who, (LEVEL[urgency] and LEVEL[urgency] .. " · " or "") .. nameOf(e), x)))
    m.why:SetText(r.hidden and (S.Rule(e, "hide") and L["Hidden by your rule"] or L["Muted"]) or reason(e, row.where))
    place(m.why, x, 41, room, 12); m.why:Show()
    if ring > 0 then
        b.toast.SetText(ns.Toasts.On(e) and L["Notice on"] or L["Notice off"])
        b.toast.Refresh(ring); place(b.toast.frame, width - side - ring - 14, 17); b.toast.frame:Show()
    end
    if todo > 0 then
        b.todo.SetText(S.Kept(e) and L["Done"] or L["To do"])
        b.todo.Refresh(todo); place(b.todo.frame, width - side - (ring > 0 and ring + 6 or 0) - todo - 14, 17); b.todo.frame:Show()
    end
    b.move.Refresh(side); place(b.move.frame, width - side - 8, 17); b.move.frame:Show()
    m.hover.when = r.at; m.hover:Show()
end

-- A row keeps its ID while others arrive, so that the list stays where the player is reading.
local ids, last = setmetatable({}, { __mode = "k" }), 0
local function notice(r, place)
    local e = r.entry
    if not ids[e] then last = last + 1; ids[e] = last end
    local id = "n" .. ids[e] .. (r.nth and "." .. r.nth or "")
    if e == W.entry and not W.selected and (not r.nth or not W.nth or r.nth == W.nth) then W.selected, W.place = id, place end
    return { id = id, kind = "notice", row = r, where = W.where }
end

-- A row that stands for several can be opened. The others then follow it, each with its own details and rules.
local function add(out, r)
    out[#out + 1] = notice(r, r.place)
    local open = false
    for _, one in ipairs(r.stack or {}) do open = open or W.spread[one.entry] or one.entry == W.entry end
    if not open then return end
    for i = 2, #r.stack do
        local row = notice(r.stack[i], r.place)
        row.part = true
        out[#out + 1] = row
    end
end

local function filtered() return next(W.filter) ~= nil end
local function data(rows, all)
    local out = {}
    W.selected, W.place = nil, nil
    W.front, W.counts = {}, { guess = 0 } -- front: what the badge counts, for the marks in a search
    local fold, guesses = I.Fold(all), {}
    for _, id in ipairs(ns.DRAWERS) do
        W.counts[id] = #fold[id]
        for _, r in ipairs(fold[id]) do
            if r.counts then W.front[r.entry] = true end
            if not r.hidden and r.guess then guesses[#guesses + 1] = r end
        end
    end
    W.counts.guess = #guesses
    if W.at == "guess" and #guesses == 0 then W.at = "alert" end
    if W.at == "guess" then table.sort(guesses, function(a, b) return a.row.order < b.row.order end) end
    -- Search and filters look into every drawer, and list every line.
    local found = filtered()
    W.where = found or W.at == "guess"
    if not found then rows = W.at == "guess" and guesses or fold[W.at] end
    if W.by == "addon" then
        local groups, order = {}, {}
        for _, r in ipairs(rows) do
            local key = r.entry.addon or r.entry.name or ""
            local g = groups[key]
            if not g then g = { key = key, title = nameOf(r.entry), new = 0 }; groups[key] = g; order[#order + 1] = g end
            g[#g + 1] = r
            if marked(r) then g.new = g.new + 1 end
        end
        for _, g in ipairs(order) do
            local title = g.new > 0 and L["%s (%d, %d new)"]:format(g.title, #g, g.new) or L["%s (%d)"]:format(g.title, #g)
            out[#out + 1] = { id = "group:" .. g.key, kind = "group", key = g.key, text = title, shut = W.shut[g.key] }
            if not W.shut[g.key] then for _, r in ipairs(g) do add(out, r) end end
        end
        return out
    end
    local cut
    for i, r in ipairs(rows) do
        if not cut and not r.new and not S.ReadAlone(r.entry) then
            cut = true
            out[#out + 1] = { id = "cut", kind = "cut", text = i > 1 and L["You last looked here"] or L["Nothing new since you last looked"] }
        end
        add(out, r)
    end
    return out
end

local function choose(_, row)
    if row.kind == "group" then W.shut[row.key] = not W.shut[row.key] or nil; return W.Refresh() end
    local e, again = row.row.entry, W.selected == row.id
    for _, one in ipairs(row.row.stack or {}) do W.spread[one.entry] = not again or nil end
    W.busy = true; drawer.Close(); W.busy = nil
    if not again then
        W.entry, W.nth = e, row.row.nth
        W.scope = e.addon and "addon" or "like"
        drawer.Open("notice", nameOf(e))
    end
    W.Refresh()
end

-- Filters and rules ----------------------------------------------------------------------------------------

-- The menu needs an ID for every line: "*" is no choice, "?" is an unknown addon.
local function options(all, choices, current)
    local out = { { id = "*", title = all, mark = "radio", checked = current == nil } }
    for _, c in ipairs(choices) do out[#out + 1] = { id = c[1], title = c[2], mark = "radio", checked = c[1] == current } end
    return out
end
local function choices(ids, names)
    local out = {}
    for i, id in ipairs(ids) do out[i] = { id, names[id] } end
    return out
end

-- A button that shows a choice and opens a menu to change it.
local function picker(parent, title, entries, set)
    local b
    b = control(parent, { kind = "button", title = title(), width = 120, minWidth = 60, indicator = true, align = "left", emphasis = "secondary",
        run = function()
            if menu.frame:IsShown() and W.picking == b then return menu.Close() end
            local e, scope = W.entry, W.scope
            W.picking = b
            menu.Open(b.frame, entries(), function(id)
                -- A rule is only for the notice whose menu this was.
                if parent == main or e == W.entry and scope == W.scope then set(id ~= "*" and id or nil) end
            end, 230)
        end })
    b.title = title
    return b
end

-- The drawer of a notice ---------------------------------------------------------------------------------------

-- What the player chose for this scope: a drawer, "hide", or nil. An older rule to always show it means Alerts.
local function chosenPlace(e, scope)
    local hide = S.Chosen(e, scope, "hide")
    return hide and "hide" or S.Chosen(e, scope, "drawer") or hide == false and "alert" or nil
end

-- How often the player agreed with each clue, and how often not. Only counts, on this computer.
local function judge(why, right, by)
    local a = S.account
    if type(a.judged) ~= "table" then a.judged = {} end
    local key = why .. (right and ".right" or ".wrong")
    local n = a.judged[key]
    a.judged[key] = math.max(0, (type(n) == "number" and n or 0) + by)
end

local function move(e, scope, id)
    local drawer, why = ns.Clues.Drawer(e)
    local judged = id and why ~= "you" and not S.Hidden(e)
    local before, hide = W.found, nil
    if id then hide = id == "hide" end
    local oldDrawer = S.SetRule(e, scope, "drawer", id ~= "hide" and id or nil)
    local oldHide = S.SetRule(e, scope, "hide", hide)
    if judged then judge(why, id == drawer, 1) end
    local whose = scope == "addon" and nameOf(e) or L["Lines like this"]
    W.undo = { said = (id == "hide" and L["%s: hidden from the history"] or id and L["%s: now in %s"] or L["%s: sorted automatically"]):format(whose, DRAWER[id]),
        run = function()
            S.SetRule(e, scope, "drawer", oldDrawer); S.SetRule(e, scope, "hide", oldHide)
            if judged then judge(why, id == drawer, -1) end
        end }
    ns.Changed(true)
    if id == "hide" then ns.Report("rule.hidden", before - W.found) elseif judged then ns.Report("moved." .. why, id == drawer and "right" or "wrong") end
end

-- on: true, false, or nil for automatic.
function setToast(e, scope, on)
    local auto, why = ns.Toasts.Auto(e)
    local wrong = not S.account.noAutoToasts and S.Rule(e, "toast") == nil and on ~= nil and on ~= auto
    local old = S.SetRule(e, scope, "toast", on)
    if wrong then judge("toast." .. why, false, 1) end
    W.undo = { said = (on and L["%s: also as a notice"] or on == false and L["%s: no notice"] or L["%s: notices are automatic"]):format(scope == "addon" and nameOf(e) or L["Lines like this"]),
        run = function()
            S.SetRule(e, scope, "toast", old)
            if wrong then judge("toast." .. why, false, -1) end
        end }
    ns.Report("toast", ns.Toasts.On(e))
    ns.Changed(true)
end

local function places()
    local out = {}
    for i, id in ipairs(ns.DRAWERS) do out[i] = { id, DRAWER[id] } end
    out[#out + 1] = { "hide", L["Hide"] }
    return out
end

function openMove(anchor, e, scope)
    if menu.frame:IsShown() and W.picking == anchor then return menu.Close() end
    W.picking = anchor
    menu.Open(anchor, options(L["Automatic"], places(), chosenPlace(e, scope)), function(id)
        if S.Has(e) then move(e, scope, id ~= "*" and id or nil) end
    end, 200)
end

local function addons()
    local seen, out = {}, {}
    for _, r in ipairs((S.View({ hidden = true }))) do
        local key = r.entry.addon or "?"
        if not seen[key] then seen[key] = true; out[#out + 1] = { key, r.entry.addon and nameOf(r.entry) or L["Unknown addon"] } end
    end
    table.sort(out, function(a, b) return strlower(a[2]) < strlower(b[2]) end)
    return out
end
local function atLeast(id) return id == "emergency" and URGENCY[id] or L["%s or higher"]:format(URGENCY[id]) end

local function setFilter(field)
    return function(value)
        W.filter[field] = value; W.top = true; W.Refresh()
        -- Whether it found some notices and left others out.
        if value then ns.Report("filter." .. field, W.found > 0 and W.found < #(S.View({ hidden = W.hidden }))) end
    end
end
local FILTERS = {
    { "addon", function() return L["All addons"] end, addons },
    { "type", function() return L["All types"] end, function() return choices(ns.TYPES, TYPE) end },
    { "urgency", function() return L["Any urgency"] end, function()
        local out = {}
        for i = 2, #ns.URGENCY do out[#out + 1] = { ns.URGENCY[i], atLeast(ns.URGENCY[i]) } end
        return out
    end },
    { "category", function() return L["All categories"] end, function()
        -- Another addon can send a category that this version does not know. It stays as it was sent.
        local out, seen = choices(ns.CATEGORIES, CATEGORY), {}
        for _, r in ipairs((S.View({ hidden = true }))) do
            local id = S.Category(r.entry)
            if not CATEGORY[id] and not seen[id] then seen[id] = true; out[#out + 1] = { id, id } end
        end
        return out
    end },
}
local function filterTitle(field, all)
    local v = W.filter[field]
    if not v then return all() end
    if field == "addon" then return v == "?" and L["Unknown addon"] or W.addonTitle or v end
    if field == "type" then return TYPE[v] end
    if field == "urgency" then return atLeast(v) end
    return CATEGORY[v] or v
end

local function save(field, value, said)
    local e, scope = W.entry, W.scope
    local old = S.SetRule(e, scope, field, value)
    W.undo = { said = said or L["Rule saved"], run = function() S.SetRule(e, scope, field, old) end }
    ns.Changed(true)
end
-- Whether repeats are grouped, as this scope says it.
local function state(field)
    local chosen = S.Chosen(W.entry, W.scope, field)
    if chosen ~= nil then return chosen end
    return W.scope ~= "like" or S.Rule(W.entry, "group") ~= false
end
-- A choice that is already the default is not kept as a rule.
local function switch(field, want, said)
    local e, scope = W.entry, W.scope
    local old = S.SetRule(e, scope, field, nil)
    if state(field) ~= want then S.SetRule(e, scope, field, want) end
    W.undo = { said = said, run = function() S.SetRule(e, scope, field, old) end }
    ns.Changed(true)
end

local function buildDrawer(body)
    text.title, text.detail = label(body, "GameFontNormalLarge", INK), label(body, "GameFontHighlight", INK)
    text.from = label(body, "GameFontHighlightSmall", DIM)
    text.rules, text.hide = label(body, "GameFontNormalLarge", GOLD), label(body, "GameFontHighlightSmall", INK)
    text.toast = label(body, "GameFontHighlightSmall", INK)
    text.group, text.urgency = label(body, "GameFontHighlightSmall", INK), label(body, "GameFontHighlightSmall", INK)
    text.category, text.unknown = label(body, "GameFontHighlightSmall", INK), label(body, "GameFontHighlightSmall", DIM)
    for key, title in pairs({ rules = L["Your rules"], hide = L["Where it goes"], toast = L["Also show it as a notice"], group = L["Repeats"], urgency = L["Urgency"],
        category = L["Category"], unknown = L["These apply to lines like this one, because the sender is unknown."] }) do text[key]:SetText(title) end
    rule.scope = control(body, { kind = "radio", get = function() return W.scope end, set = function(id) menu.Close(); W.scope = id; W.Refresh() end,
        choices = { { id = "addon", title = L["Everything from this addon"] }, { id = "like", title = L["Only lines like this"] } } })
    rule.keep = control(body, { kind = "button", title = L["Add to To do"], width = 200, minWidth = 60, emphasis = "secondary", run = function() W.Todo(W.entry) end })
    rule.hide = control(body, { kind = "button", title = L["Automatic"], width = 120, minWidth = 60, indicator = true, align = "left", emphasis = "secondary",
        run = function() openMove(rule.hide.frame, W.entry, W.scope) end })
    rule.hide.title = function()
        if not W.entry then return " - " end
        local id = chosenPlace(W.entry, W.scope)
        return id == "hide" and L["Hide"] or DRAWER[id] or L["Automatic (%s)"]:format(DRAWER[(ns.Clues.Drawer(W.entry))])
    end
    rule.toast = control(body, { kind = "segments", choices = { { id = "auto", title = L["Automatic"] }, { id = "on", title = L["Yes"] }, { id = "off", title = L["No"] } },
        get = function()
            local on = W.entry and S.Chosen(W.entry, W.scope, "toast")
            return on and "on" or on == false and "off" or "auto"
        end,
        set = function(id) if id == "auto" then setToast(W.entry, W.scope, nil) else setToast(W.entry, W.scope, id == "on") end end })
    rule.group = control(body, { kind = "segments", choices = { { id = "group", title = L["Group"] }, { id = "each", title = L["List each one"] } },
        get = function() return W.entry and not state("group") and "each" or "group" end,
        set = function(id) switch("group", id == "group", L["Rule saved"]) end })
    -- What applies without a choice here: the choice for the whole addon, or else what came with the notice.
    local function default(field, names, plain)
        local e = W.entry
        local addon = W.scope == "like" and e.addon and S.Chosen(e, "addon", field)
        if addon then return L["As for the addon (%s)"]:format(names[addon] or addon) end
        return L["As sent (%s)"]:format(plain(e))
    end
    local function chosen(field, names, plain)
        return function()
            if not W.entry then return " - " end
            local id = S.Chosen(W.entry, W.scope, field)
            return id and (names[id] or id) or default(field, names, plain)
        end
    end
    local function sentUrgency(e) return URGENCY[e.urgency] end
    local function sentCategory(e) return CATEGORY[e.category or "other"] or e.category end
    rule.urgency = picker(body, chosen("urgency", URGENCY, sentUrgency), function()
        return options(default("urgency", URGENCY, sentUrgency), choices(ns.URGENCY, URGENCY), S.Chosen(W.entry, W.scope, "urgency"))
    end, function(id) save("urgency", id) end)
    rule.category = picker(body, chosen("category", CATEGORY, sentCategory), function()
        return options(default("category", CATEGORY, sentCategory), choices(ns.CATEGORIES, CATEGORY), S.Chosen(W.entry, W.scope, "category"))
    end, function(id) save("category", id) end)
end

local function drawDrawer(body, width)
    if not text.title then buildDrawer(body) end
    local e, y = W.entry, 4
    local function line(s, gap)
        s:SetWidth(width); place(s, 0, y); s:Show()
        y = y + s:GetStringHeight() + gap
    end
    text.title:SetText(ns.Literal(ns.Plain(e.title))); line(text.title, 6)
    text.detail:SetText(e.detail and ns.Literal(ns.Plain(e.detail)) or "")
    if e.detail then line(text.detail, 8) else text.detail:Hide() end
    local seen = {}
    for i = #(e.times or {}), math.max(1, #(e.times or {}) - 4), -1 do seen[#seen + 1] = L["%s (%s)"]:format(exact(e.times[i]), when(e.times[i])) end
    text.from:SetText(table.concat({
        e.addon and (e.by and L["From %s, sent by %s."]:format(nameOf(e), e.by) or L["From %s."]:format(nameOf(e))) or L["The sender could not be found."],
        L["Type: %s. Urgency: %s. Category: %s."]:format(TYPE[e.type], URGENCY[S.Urgency(e)], categoryOf(e)),
        L["Recorded from: %s."]:format(METHOD[e.method] or e.method),
        (e.result and RESULT[e.result] and RESULT[e.result] .. "\n" or "") .. (S.Hidden(e) and L["Now: hidden."] or reason(e, true) .. ((W.place or I.Front(e) and "focus" or I.Place(e)) == "activity" and " " .. L["Not counted as new."] or "")),
        e.count > 1 and L["Seen %d times, last at:"]:format(e.count) .. "\n" .. table.concat(seen, "\n") or L["Seen %s (%s)."]:format(exact(e.at), when(e.at)),
    }, "\n"))
    text.from:SetSpacing(3); line(text.from, 18)
    rule.keep.SetText(S.Kept(e) and L["Done"] or L["Add to To do"])
    put(rule.keep, 0, y - 8, math.min(width, 200)); y = y + rule.keep.frame:GetHeight() + 10
    line(text.rules, 8)
    if e.addon then
        text.unknown:Hide(); put(rule.scope, 0, y, width); y = y + rule.scope.frame:GetHeight() + 10
    else
        rule.scope.frame:Hide(); line(text.unknown, 10)
    end
    for _, key in ipairs({ "hide", "toast", "group", "urgency", "category" }) do
        if key == "toast" and not ns.Toasts.Can(e) then text.toast:Hide(); rule.toast.frame:Hide() else
        line(text[key], 4)
        if rule[key].title then rule[key].SetText(rule[key].title()) end
        put(rule[key], 0, y, width); y = y + rule[key].frame:GetHeight() + 10
        end
    end
    return y
end

-- The window -----------------------------------------------------------------------------------------------

local function buildMain(body)
    main = CreateFrame("Frame", nil, body); main:SetPoint("TOPLEFT")
    probe = label(main, "GameFontHighlight", INK); probe:Hide()
    area = CreateFrame("Frame", nil, main)
    text.sum, text.none = label(main, "GameFontHighlight", INK), label(area, "GameFontHighlight", DIM)
    text.none:SetJustifyH("CENTER"); text.none:SetPoint("TOP", 0, -50)
    menu = assert(lib.NewActionMenu(view.frame))
    list = assert(lib.NewList(area, { alternating = true, measure = function(row) return row.kind == "notice" and ROW or HEAD end,
        bind = drawRow, select = choose, selected = function() return W.selected end }))
    list.frame:SetPoint("TOPLEFT")
    rail = assert(lib.NewList(main, { measure = function() return 34 end, selected = function() return not filtered() and W.at or nil end,
        select = function(_, row) W.Go(row.id) end,
        bind = function(b, row, width)
            local m = b.missedThat
            if not m then m = { name = label(b, "GameFontHighlight", INK), count = label(b, "GameFontHighlight", DIM) }; b.missedThat = m; m.count:SetJustifyH("RIGHT") end
            m.name:SetWordWrap(false); m.name:SetText(row.name); place(m.name, 10, 10, width - 56, 14)
            m.count:SetText(row.count); place(m.count, width - 46, 10, 38, 14)
        end }))
    drawer = assert(lib.NewDrawer(area, { back = L["Back to list"], sideWidth = 290, minListWidth = 280, minHeight = 160, render = drawDrawer,
        closed = function() menu.Close(); W.entry, W.nth = nil, nil; if not W.busy then W.Refresh() end end }))

    tools.search = control(main, { kind = "search", tip = L["Search"], searchDelay = 0.2, get = function() return W.filter.search or "" end,
        set = function(v) setFilter("search")(strtrim(v) ~= "" and v or nil) end })
    tools.by = control(main, { kind = "segments", get = function() return W.by end, set = function(id) W.by, W.top = id, true; W.Refresh() end,
        choices = { { id = "time", title = L["By time"] }, { id = "addon", title = L["By addon"] } } })
    for _, f in ipairs(FILTERS) do
        local field, all, entries = unpack(f)
        tools[field] = picker(main, function() return filterTitle(field, all) end, function() return options(all(), entries(), W.filter[field]) end,
            function(id)
                if field == "addon" then for _, a in ipairs(addons()) do if a[1] == id then W.addonTitle = a[2] end end end
                setFilter(field)(id)
            end)
    end
    tools.busy = control(main, { kind = "button", title = L["While I was busy"], tip = L["Only what came during a fight or while you were away"], width = 120, minWidth = 60, emphasis = "secondary",
        run = function() W.busyOnly = not W.busyOnly or nil; W.top = true; W.Refresh() end })
    tools.place = control(main, { kind = "button", title = L["Alerts"], width = 120, minWidth = 60, indicator = true, align = "left", emphasis = "secondary",
        run = function()
            if menu.frame:IsShown() and W.picking == tools.place then return menu.Close() end
            W.picking = tools.place
            local out = {}
            for i, row in ipairs(W.Rail()) do out[i] = { id = row.id, title = L["%s (%d)"]:format(row.name, row.count), mark = "radio", checked = row.id == W.at } end
            menu.Open(tools.place.frame, out, W.Go, 200)
        end })
    text.place = label(main, "GameFontHighlightSmall", DIM)
    tools.clear = control(main, { kind = "button", title = L["Clear"], tip = L["Clear search and filters"], width = 60, minWidth = 40, run = function()
        W.filter = {}; W.top = true
        tools.search.Clear(); W.Refresh()
    end })
    foot.text = label(main, "GameFontHighlightSmall", DIM)
    foot.hidden = control(main, { kind = "button", title = L["Show hidden"], width = 110, minWidth = 60, run = function() W.hidden = not W.hidden; W.Refresh() end })
    foot.undo = control(main, { kind = "button", title = L["Undo"], width = 80, minWidth = 60, run = function()
        local undo = W.undo
        local before = W.found
        W.undo = nil
        if undo then undo.run() end
        ns.Changed(true)
        ns.Report("undo", W.found - before) -- how many rows came back
    end })
end

-- The drawers with their number of rows, for the list on the left or the menu of a narrow window.
function W.Rail()
    local out = {}
    for i, id in ipairs(ns.DRAWERS) do out[i] = { id = id, name = DRAWER[id], count = W.counts[id] } end
    if W.counts.guess > 0 then out[#out + 1] = { id = "guess", name = L["Guesses"], count = W.counts.guess } end
    local needs = #S.Needs()
    if needs > 0 then out[#out + 1] = { id = "needs", name = L["To do"], count = needs } end
    return out
end
function W.Find(filter)
    W.Go("alert"); W.filter = filter; W.Refresh()
end
function W.Go(id)
    if id == "needs" then return ns.CatchUp.Open() end
    W.at, W.top, W.filter = id, true, {}
    tools.search.Clear(); W.busy = true; drawer.Close(); W.busy = nil
    W.Refresh()
end

local function summary(sum)
    local out = {}
    if sum.lookedAt then out[1] = L["Last looked: %s."]:format(when(sum.lookedAt)) end
    out[#out + 1] = sum.new == 1 and L["1 new notice from 1 addon."] or sum.addons == 1 and L["%d new notices from 1 addon."]:format(sum.new)
        or L["%d new notices from %d addons."]:format(sum.new, sum.addons)
    if sum.urgent > 0 then out[#out + 1] = L["Urgent: %d."]:format(sum.urgent) end
    if sum.questions > 0 then out[#out + 1] = L["Questions: %d."]:format(sum.questions) end
    return table.concat(out, " ")
end

local function drawMain(width, height, sum)
    main:Show()
    if W.entry and not S.Has(W.entry) then W.busy = true; drawer.Close(); W.busy = nil end
    local y = 0
    text.sum:SetShown(sum.new > 0)
    if sum.new > 0 then
        text.sum:SetText(summary(sum)); place(text.sum, 2, 2, width - 4)
        y = text.sum:GetStringHeight() + 12
    end
    -- Search takes what is left of its line. The filters wrap.
    local by = math.min(width, 2 * math.max(100, wide(L["By time"], 40), wide(L["By addon"], 40)))
    local together = width - by - 8 >= 150
    put(tools.search, 0, y, together and width - by - 8 or width)
    if not together then y = y + 34 end
    put(tools.by, together and width - by or 0, y, by); y = y + 34
    local x = 0
    local function flow(c, w)
        if x > 0 and x + w > width then x, y = 0, y + 32 end
        put(c, x, y, w); x = x + w + 6
    end
    local left = width >= 640 and RAIL + 10 or 0
    if left == 0 then
        local title = W.at == "guess" and L["Guesses"] or DRAWER[W.at]
        tools.place.SetText(title); flow(tools.place, wide(title, 40))
    else tools.place.frame:Hide() end
    for _, f in ipairs(FILTERS) do
        local c = tools[f[1]]
        c.SetText(c.title()); flow(c, wide(c.title(), 40, 190))
    end
    tools.busy.SetText(W.busyOnly and L["Everything"] or L["While I was busy"]); flow(tools.busy, wide(L["While I was busy"], 30))
    local filter = { hidden = W.hidden, busy = W.busyOnly }
    local all, hidden = S.View(filter)
    for k, v in pairs(W.filter) do filter[k] = v end
    if filter.addon == "?" then filter.addon = "" end
    local rows = filtered() and S.View(filter) or all
    W.found = #rows
    local shown = data(rows, all)
    if filtered() then flow(tools.clear, wide(L["Clear"], 26)) else tools.clear.frame:Hide() end
    y = y + 36
    text.place:SetText(filtered() and L["Found in all drawers: %d"]:format(#rows) or ABOUT[W.at])
    place(text.place, left + 2, y, width - left - 4); y = y + text.place:GetStringHeight() + 8

    -- In a very small window the page scrolls, so that the list and the details stay usable.
    local room = math.max(160, height - y - 34)
    height = y + room + 34
    main:SetSize(width, height)
    place(area, left, y, width - left, room)
    rail.frame:SetShown(left > 0)
    if left > 0 then place(rail.frame, 0, y); assert(rail.Render(W.Rail(), RAIL, room, 0)) end
    if W.entry then drawer.Refresh() end
    local at = W.top and 0 or nil
    if not at and list.scroll:GetVerticalScroll() < 1 then at = 0 end -- at the top, new notices come into view
    W.top = nil
    local space, beside = drawer.AvailableWidth()
    assert(list.Render(shown, math.max(100, space), room, at))
    text.none:SetShown(#shown == 0 and (beside or not W.entry)); text.none:SetWidth(math.max(1, space - 40))
    if #shown == 0 then
        text.none:SetText(S.newer == "account" and ns.NEWER.account or filtered() and L["No notices match. Clear the search and filters to see all."]
            or #all > 0 and L["Nothing in here."] or hidden > 0 and L["Everything recorded is hidden."] or L["Nothing recorded yet. Notices from your addons will appear here. They are kept for 7 days."])
    end

    local low = height - 28
    local right = width
    local function button(c, title, on)
        c.frame:SetShown(on)
        if not on then return end
        local w = wide(title, 30)
        c.SetText(title); put(c, right - w, low, w); right = right - w - 8
    end
    button(foot.hidden, W.hidden and L["Hide them"] or L["Show hidden"], hidden > 0 or W.hidden)
    button(foot.undo, L["Undo"], W.undo ~= nil)
    foot.text:SetText(W.undo and W.undo.said or hidden > 0 and L["%d hidden: muted notices and your rules"]:format(hidden) or L["Nothing is hidden"])
    place(foot.text, 2, low + 8, right - 6); foot.text:SetMaxLines(1)
    return height
end

local host = { width = 800, height = 620, minHeight = 340 }
host.controls = { settings = function() ns.Settings.Open() end, titles = { settings = L["Settings"] } }
function host.render(body, width, _, height)
    if not main then buildMain(body) end
    return drawMain(width, height, W.sum)
end

-- Closing the window means that the player has seen everything.
function host.closed()
    if W.clock then W.clock:Cancel(); W.clock = nil end
    W.entry, W.nth, W.undo, W.hidden, W.busyOnly, W.at = nil, nil, nil, nil, nil, "alert"
    wipe(W.spread)
    -- Above 100% LibThatThat can make the frame smaller to fit the screen. That is not a size that the player chose.
    if math.max((ns.Settings.Look() or {}).scale or 1, view.frame:GetScale()) <= 1 then host.width, host.height = view.frame:GetSize() end
    local at = lib.CapturePosition(view.frame, UIParent, "TOPLEFT")
    if at then at.width, at.height = host.width, host.height; S.account.window = at end
    S.Look()
    ns.Changed(true)
end

local function build()
    local why
    lib, why = ns.LTTProvider(20, "NewWindow", "NewList", "NewDrawer", "NewControl", "NewForm", "NewActionMenu", "NewConfirmation")
    if not lib then ns.Say(L["The window cannot open: %s"]:format(tostring(why))); return end
    host.title = L["MissedThat"]
    local saved = S.account.window
    if type(saved) ~= "table" then saved = nil end
    if saved and type(saved.width) == "number" and type(saved.height) == "number" then host.width, host.height = saved.width, saved.height end
    view = assert(lib.NewWindow(ns.Settings.Dress(host)))
    W.view = view
    -- The player pulls the corner: this size counts at every scale.
    local sizing
    hooksecurefunc(view.frame, "StartSizing", function() sizing = true end)
    hooksecurefunc(view.frame, "StopMovingOrSizing", function(f)
        if sizing then sizing = nil; host.width, host.height = f:GetSize() end
    end)
    if not view.controls then -- another addon brought a library that does not know them
        W.gear = control(view.frame, { kind = "icon", icon = "Interface\\Buttons\\UI-OptionsButton", width = 24, tip = L["Settings"], run = host.controls.settings })
        W.gear.Refresh(24); W.gear.frame:SetPoint("RIGHT", view.close, "LEFT", -4, 0)
    end
    local at = saved and lib.FitPosition(view.frame, UIParent, { point = "TOPLEFT", x = saved.x, y = saved.y })
    if at then view.frame:ClearAllPoints(); view.frame:SetPoint(at.point, UIParent, at.point, at.x, at.y) end
    return true
end

function W.IsShown() return view ~= nil and view.frame:IsShown() end
function W.Refresh(sum)
    if not W.IsShown() then return end
    W.sum = sum or S.Summary()
    host.title = L["MissedThat"] .. " · " .. (W.sum.new > 0 and L["%d new"]:format(W.sum.new) or L["nothing new"])
    view.Refresh()
end
function W.Show()
    if not view and not build() then return end
    if drawer then W.busy = true; drawer.Close(); W.busy = nil end
    W.top = true
    W.sum = S.Summary()
    view.scroll:SetVerticalScroll(0)
    view.Open()
    W.Refresh()
    -- The times since each notice move on, also when nothing new comes in.
    if W.IsShown() and not W.clock then W.clock = C_Timer.NewTicker(30, function() W.Refresh() end) end
    if W.IsShown() then ns.Report("window", InCombatLockdown() and "in a fight" or "open") end
end
function W.Toggle()
    if W.IsShown() then view.Close() else W.Show() end
end

-- For tests.
function W.Parts() return { list = list, drawer = drawer, menu = menu, tools = tools, foot = foot, rule = rule, text = text, rail = rail } end

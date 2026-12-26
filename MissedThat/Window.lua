-- The history window. LibThatThat draws it. This file decides what it says.
local _, ns = ...
local L, S, I = ns.L, ns.Store, ns.Interest
local W = { page = "list", by = "time", filter = {}, shut = {}, open = {}, spread = setmetatable({}, { __mode = "k" }), scope = "addon" }
ns.Window = W

local URGENCY = { very_low = L["Very low"], low = L["Low"], normal = L["Normal"], high = L["High"], emergency = L["Emergency"] }
local TYPE = { event = L["Event"], question = L["Question"], error = L["Error"], status = L["Addon status"],
    update = L["Update available"], reply = L["Command reply"] }
local CATEGORY = { combat = L["Combat"], group = L["Group"], loot = L["Loot"], money = L["Sales and money"], quests = L["Quests"],
    world = L["Rares and world events"], skills = L["Skills and reputation"], supplies = L["Supplies and cooldowns"],
    addons = L["Addon messages"], other = L["Other"] }
local SOURCES = {
    { "chat", L["Chat lines"], L["Lines that addons print to chat. Never player chat or whispers."] },
    { "popup", L["Pop-up questions"], L["Windows from addons that ask you something."] },
    { "aceconsole", L["AceConsole messages"], L["Chat lines that many addons send through a shared library."] },
    { "error", L["Error text"], L["Short lines near the top of the screen."] },
    { "raid", L["Raid warnings"], L["Large text in the middle of the screen."] },
    { "libsink", L["LibSink messages"], L["Messages from addons that let you choose where text appears."] },
    { "libtoast", L["LibToast messages"], L["Small windows that some addons show in a corner."] },
    { "libthatthat", L["LibThatThat notices"], L["Notices that addons send through a shared library, also those that were not shown."] },
}
local RESULT = { shown = L["It was shown on screen."], waited = L["It waited to be shown."], skipped = L["It was not shown: there was no room."],
    muted = L["It was not shown: you muted it."], cancelled = L["It was withdrawn before it was shown."] }
local METHOD = {}
for _, source in ipairs(SOURCES) do METHOD[source[1]] = source[2] end

local PLACE = { focus = L["Now: shown first."], activity = L["Now: shown, not counted as new."], login = L["Now: folded, because addons say much at login."],
    routine = L["Now: folded, because it is routine."] }

local BAR = { very_low = { 0.45, 0.48, 0.53 }, low = { 0.35, 0.66, 0.9 }, normal = { 0.89, 0.9, 0.92 },
    high = { 0.94, 0.63, 0.19 }, emergency = { 1, 0.29, 0.26 } }
local INK, DIM, GOLD, NEW = { 1, 0.94, 0.81 }, { 0.77, 0.75, 0.7 }, { 0.96, 0.76, 0.39 }, { 1, 0.89, 0.63 }
local ROW, HEAD = 46, 28

local lib, view, main, area, list, drawer, menu, form, ask, settings, probe
local tools, foot, rule, text = {}, {}, {}, {}

local function label(parent, font, color)
    local s = parent:CreateFontString(nil, "OVERLAY", font)
    s:SetJustifyH("LEFT"); s:SetTextColor(unpack(color))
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
        title = label(b, "GameFontHighlight", INK), detail = label(b, "GameFontHighlightSmall", DIM),
        who = label(b, "GameFontHighlightSmall", DIM), at = label(b, "GameFontHighlightSmall", DIM) }
    m.back:SetAllPoints(); m.dot:SetSize(7, 7); m.dot:SetColorTexture(1, 0.54, 0.36, 1)
    m.who:SetJustifyH("RIGHT"); m.at:SetJustifyH("RIGHT")
    for _, s in ipairs({ m.title, m.detail, m.who, m.at }) do s:SetWordWrap(false); s:SetMaxLines(1) end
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

-- Only what counts is marked as new.
local function marked(r)
    if r.place then return r.counts end
    return r.new and not r.hidden and I.Front(r.entry)
end

local function drawRow(b, row, width)
    local m = regions(b)
    for _, region in pairs(m) do region:Hide() end
    m.title:SetTextColor(unpack(INK))
    if row.kind ~= "notice" then
        m.back:SetColorTexture(0.07, 0.085, 0.1, 1); m.back:Show()
        m.title:SetTextColor(unpack(GOLD)); m.title:SetText(row.text); m.title:Show()
        if row.kind == "group" then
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
    local pic = iconOf(e)
    if pic then
        m.pic:SetTexture(pic); m.pic:SetTexCoord(0.07, 0.93, 0.07, 0.93); place(m.pic, 12, 7, 30, 30); m.pic:Show()
    else
        m.tile:SetColorTexture(0.2, 0.25, 0.3, 1); place(m.tile, 12, 7, 30, 30); m.tile:Show()
        m.letter:SetText(e.addon and nameOf(e):match("[%z\1-\127\194-\244][\128-\191]*") or "?")
        m.letter:ClearAllPoints(); m.letter:SetPoint("CENTER", m.tile); m.letter:Show()
    end
    local side = math.min(130, math.floor(width * 0.34))
    local x, room = 50, width - 50 - side - 14
    if row.part then m.pic:Hide(); m.tile:Hide(); m.letter:Hide() end
    local new, receipt = marked(r) and not row.part, r.stack and r.place == "activity"
    if new then place(m.dot, x, 10); m.dot:Show(); m.title:SetTextColor(unpack(NEW)) end
    local inset = new and 13 or 0
    m.title:SetText(headline(e) .. (r.count > 1 and not receipt and "  |cffc4bfb3x" .. r.count .. "|r" or ""))
    place(m.title, x + inset, 7, room - inset, 14); m.title:Show()
    local detail = e.detail and ns.Plain(e.detail) or ""
    if r.hidden then
        local why = S.Rule(e, "hide") and L["Hidden by your rule"] or e.type == "reply" and L["Command reply"] or L["Muted"]
        detail = detail ~= "" and why .. " · " .. detail or why
    end
    if receipt then detail = L["%d lines together"]:format(r.count) end
    m.detail:SetText(detail); place(m.detail, x, 25, room, 12); m.detail:Show()
    m.who:SetText(nameOf(e)); place(m.who, width - side - 8, 8, side); m.who:Show()
    m.at:SetText(when(r.at)); place(m.at, width - side - 8, 25, side); m.at:Show()
end

-- A row keeps its ID while others arrive, so that the list stays where the player is reading.
local ids, last = setmetatable({}, { __mode = "k" }), 0
local function notice(r, place)
    local e = r.entry
    if not ids[e] then last = last + 1; ids[e] = last end
    local id = "n" .. ids[e] .. (r.nth and "." .. r.nth or "")
    if e == W.entry and not W.selected and (not r.nth or not W.nth or r.nth == W.nth) then W.selected, W.place = id, place end
    return { id = id, kind = "notice", row = r }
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
local function data(rows)
    local out = {}
    W.selected, W.place = nil, nil
    -- Search and filters cover everything, so nothing is folded then.
    local fold = not filtered() and I.Fold(rows)
    if W.by == "addon" then
        local groups, order = {}, {}
        for _, r in ipairs(fold and fold.all or rows) do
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
    local function folds()
        for _, f in ipairs(fold and { { "login", L["At login (%d)"] }, { "routine", L["Routine (%d)"] } } or {}) do
            local all = fold[f[1]]
            if #all > 0 then
                out[#out + 1] = { id = "fold:" .. f[1], kind = "group", fold = f[1], text = f[2]:format(#all), shut = not W.open[f[1]] }
                if W.open[f[1]] then for _, r in ipairs(all) do add(out, r) end end
            end
        end
        fold = nil
    end
    local cut
    for i, r in ipairs(fold and fold.stream or rows) do
        if not cut and not r.new then
            cut = true
            folds()
            out[#out + 1] = { id = "cut", kind = "cut", text = i > 1 and L["You last looked here"] or L["Nothing new since you last looked"] }
        end
        add(out, r)
    end
    folds()
    return out
end

local function choose(_, row)
    if row.fold then W.open[row.fold] = not W.open[row.fold] or nil; return W.Refresh() end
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
            local e, scope = W.entry, W.scope
            menu.Open(b.frame, entries(), function(id)
                -- A rule is only for the notice whose menu this was.
                if parent == main or e == W.entry and scope == W.scope then set(id ~= "*" and id or nil) end
            end, 230)
        end })
    b.title = title
    return b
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

local function setFilter(field) return function(value) W.filter[field] = value; W.top = true; W.Refresh() end end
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
local function who() return W.scope == "addon" and nameOf(W.entry) or L["Lines like this"] end

local function buildDrawer(body)
    text.title, text.detail = label(body, "GameFontNormalLarge", INK), label(body, "GameFontHighlight", INK)
    text.from = label(body, "GameFontHighlightSmall", DIM)
    text.rules, text.hide = label(body, "GameFontNormalLarge", GOLD), label(body, "GameFontHighlightSmall", INK)
    text.group, text.urgency = label(body, "GameFontHighlightSmall", INK), label(body, "GameFontHighlightSmall", INK)
    text.category, text.unknown = label(body, "GameFontHighlightSmall", INK), label(body, "GameFontHighlightSmall", DIM)
    for key, title in pairs({ rules = L["Your rules"], hide = L["Show this"], group = L["Repeats"], urgency = L["Urgency"],
        category = L["Category"], unknown = L["These apply to lines like this one, because the sender is unknown."] }) do text[key]:SetText(title) end
    rule.scope = control(body, { kind = "radio", get = function() return W.scope end, set = function(id) menu.Close(); W.scope = id; W.Refresh() end,
        choices = { { id = "addon", title = L["Everything from this addon"] }, { id = "like", title = L["Only lines like this"] } } })
    rule.hide = control(body, { kind = "segments", choices = { { id = "auto", title = L["Automatic"] }, { id = "show", title = L["Always"] }, { id = "hide", title = L["Never"] } },
        get = function()
            local hide = W.entry and S.Chosen(W.entry, W.scope, "hide")
            return hide and "hide" or hide == false and "show" or "auto"
        end,
        set = function(id)
            local said = id == "hide" and L["%s: hidden from the history"] or id == "show" and L["%s: always shown first"] or L["%s: shown automatically"]
            local value -- nil: automatic
            if id ~= "auto" then value = id == "hide" end
            save("hide", value, said:format(who()))
        end })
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
    text.title:SetText(ns.Plain(e.title)); line(text.title, 6)
    text.detail:SetText(e.detail and ns.Plain(e.detail) or "")
    if e.detail then line(text.detail, 8) else text.detail:Hide() end
    local seen = {}
    for i = #(e.times or {}), math.max(1, #(e.times or {}) - 4), -1 do seen[#seen + 1] = when(e.times[i]) end
    text.from:SetText(table.concat({
        e.addon and L["From %s."]:format(nameOf(e)) or L["The sender could not be found."],
        L["%s, %s urgency, %s."]:format(TYPE[e.type], strlower(URGENCY[S.Urgency(e)]), categoryOf(e)),
        L["Recorded from: %s."]:format(METHOD[e.method] or e.method),
        (e.result and RESULT[e.result] and RESULT[e.result] .. "\n" or "") .. (S.Hidden(e) and L["Now: hidden."] or PLACE[W.place or I.Front(e) and "focus" or I.Place(e)]),
        e.count > 1 and L["Seen %d times: %s."]:format(e.count, table.concat(seen, ", ")) or L["Seen %s."]:format(when(e.at)),
    }, "\n"))
    text.from:SetSpacing(3); line(text.from, 18)
    line(text.rules, 8)
    if e.addon then
        text.unknown:Hide(); put(rule.scope, 0, y, width); y = y + rule.scope.frame:GetHeight() + 10
    else
        rule.scope.frame:Hide(); line(text.unknown, 10)
    end
    for _, key in ipairs({ "hide", "group", "urgency", "category" }) do
        line(text[key], 4)
        if rule[key].title then rule[key].SetText(rule[key].title()) end
        put(rule[key], 0, y, width); y = y + rule[key].frame:GetHeight() + 10
    end
    return y
end

-- Settings -------------------------------------------------------------------------------------------------

local function wipeAll()
    ask = ask or assert(lib.NewConfirmation(view.frame))
    ask.Open({ title = L["Delete this history?"], label = L["Delete"], confirmTitle = L["Delete"],
        summary = L["This deletes all recorded notices of this character. Your rules stay."],
        confirm = function() S.Clear(); W.page = "list"; ns.Changed(true) end })
end

local function buildSettings(body)
    settings = CreateFrame("Frame", nil, body)
    tools.back = control(settings, { kind = "button", title = L["Back to history"], width = 140, minWidth = 60, run = function() W.Show("list") end })
    local items = { { heading = L["What to record"] } }
    for _, source in ipairs(SOURCES) do
        local id = source[1]
        items[#items + 1] = { kind = "check", look = "switch", title = source[2], help = source[3], get = function() return not S.off[id] end,
            set = function(on) S.off[id] = not on or nil end }
    end
    items[#items + 1] = { heading = L["What to show first"] }
    items[#items + 1] = { kind = "check", look = "switch", title = L["Fold login and routine lines"], help = L["They stay one click away, and search always finds them."],
        get = function() return not S.account.noFold end, set = function(on) S.account.noFold = not on or nil; ns.Changed(true) end }
    items[#items + 1] = { heading = L["Minimap"] }
    items[#items + 1] = { kind = "check", look = "switch", title = L["Show the minimap button"], help = L["You can always type /missedthat."],
        get = function() return not S.account.noMinimap end, set = function(on) S.account.noMinimap = not on or nil; ns.Minimap.Refresh() end }
    items[#items + 1] = { heading = L["Kept on this computer"] }
    items[#items + 1] = { create = function(parent)
        local f = CreateFrame("Frame", nil, parent)
        local s = label(f, "GameFontHighlight", INK); s:SetPoint("TOPLEFT")
        return { frame = f, Refresh = function(width)
            s:SetWidth(width)
            s:SetText(L["%d of %d notices. Those older than %d days are removed. Player chat, whispers and protected text are never saved."]
                :format(S.Summary().total, S.cap, S.keep / 86400))
            f:SetSize(width, s:GetStringHeight() + 8)
            return f:GetHeight()
        end }
    end }
    items[#items + 1] = { actions = { { title = L["Delete history for this character"], run = wipeAll } } }
    form = assert(lib.NewForm(settings, items, function() W.Refresh() end))
end

local function drawSettings(body, width)
    if not settings then buildSettings(body) end
    settings:Show(); settings:SetPoint("TOPLEFT")
    put(tools.back, 0, 0, wide(L["Back to history"], 30))
    place(form.frame, 0, 40)
    local height = 40 + form.Refresh(math.min(width, 560))
    settings:SetSize(width, height)
    return height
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
    drawer = assert(lib.NewDrawer(area, { back = L["Back to list"], sideWidth = 310, minListWidth = 300, minHeight = 160, render = drawDrawer,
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
    tools.clear = control(main, { kind = "button", title = L["Clear"], tip = L["Clear search and filters"], width = 60, minWidth = 40, run = function()
        W.filter = {}; W.top = true
        tools.search.Clear(); W.Refresh()
    end })
    foot.text = label(main, "GameFontHighlightSmall", DIM)
    foot.hidden = control(main, { kind = "button", title = L["Show hidden"], width = 110, minWidth = 60, run = function() W.hidden = not W.hidden; W.Refresh() end })
    foot.undo = control(main, { kind = "button", title = L["Undo"], width = 80, minWidth = 60, run = function()
        local undo = W.undo
        W.undo = nil
        if undo then undo.run() end
        ns.Changed(true)
    end })
end

local function summary(sum)
    local parts = {}
    parts[1] = sum.new == 1 and L["1 new notice"] or L["%d new notices"]:format(sum.new)
    parts[2] = sum.addons == 1 and L["from 1 addon"] or L["from %d addons"]:format(sum.addons)
    local out = table.concat(parts, " ")
    if sum.urgent > 0 then out = out .. ", " .. L["%d urgent"]:format(sum.urgent) end
    if sum.questions > 0 then out = out .. ", " .. (sum.questions == 1 and L["1 question"] or L["%d questions"]:format(sum.questions)) end
    if not sum.lookedAt then return out end
    return L["Since you last looked, %s:"]:format(when(sum.lookedAt)) .. " " .. out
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
    for _, f in ipairs(FILTERS) do
        local c = tools[f[1]]
        c.SetText(c.title()); flow(c, wide(c.title(), 40, 190))
    end
    if filtered() then flow(tools.clear, wide(L["Clear"], 26)) else tools.clear.frame:Hide() end
    y = y + 36

    local filter = { hidden = W.hidden }
    for k, v in pairs(W.filter) do filter[k] = v end
    if filter.addon == "?" then filter.addon = "" end
    local rows, hidden = S.View(filter)
    -- In a very small window the page scrolls, so that the list and the details stay usable.
    local room = math.max(160, height - y - 34)
    height = y + room + 34
    main:SetSize(width, height)
    place(area, 0, y, width, room)
    local shown = data(rows)
    if W.entry then drawer.Refresh() end
    local at = W.top and 0 or nil
    if not at and list.scroll:GetVerticalScroll() < 1 then at = 0 end -- at the top, new notices come into view
    W.top = nil
    local space, beside = drawer.AvailableWidth()
    assert(list.Render(shown, math.max(100, space), room, at))
    text.none:SetShown(#rows == 0 and (beside or not W.entry)); text.none:SetWidth(math.max(1, space - 40))
    if #rows == 0 then
        text.none:SetText(filtered() and L["No notices match. Clear the search and filters to see all."]
            or hidden > 0 and L["Everything recorded is hidden."] or L["Nothing recorded yet. Notices from your addons will appear here. They are kept for 7 days."])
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
    foot.text:SetText(W.undo and W.undo.said or hidden > 0 and L["%d hidden: command replies, muted notices and your rules"]:format(hidden) or L["Nothing is hidden"])
    place(foot.text, 2, low + 8, right - 6); foot.text:SetMaxLines(1)
    return height
end

local host = { width = 800, height = 620, minHeight = 340 }
function host.render(body, width, _, height)
    if not main then buildMain(body) end
    if W.page == "settings" then main:Hide(); return drawSettings(body, width) end
    if settings then settings:Hide() end
    return drawMain(width, height, W.sum)
end

-- Closing the window means that the player has seen everything.
function host.closed()
    W.entry, W.nth, W.undo, W.page, W.hidden = nil, nil, nil, "list", nil
    wipe(W.spread)
    local at = lib.CapturePosition(view.frame, UIParent, "TOPLEFT")
    if at then at.width, at.height = view.frame:GetSize(); S.account.window = at end
    S.Look()
    ns.Changed(true)
end

local function build()
    local why
    lib, why = ns.LTTProvider(20, "NewWindow", "NewList", "NewDrawer", "NewControl", "NewForm", "NewActionMenu", "NewConfirmation")
    if not lib then print("MissedThat: " .. L["The window cannot open: %s"]:format(tostring(why))); return end
    host.title = L["MissedThat"]
    local saved = S.account.window
    if type(saved) ~= "table" then saved = nil end
    if saved and type(saved.width) == "number" and type(saved.height) == "number" then host.width, host.height = saved.width, saved.height end
    view = assert(lib.NewWindow(host))
    W.view = view
    W.gear = control(view.frame, { kind = "icon", icon = "Interface\\Buttons\\UI-OptionsButton", width = 24, tip = L["Settings"],
        run = function() W.Show(W.page == "settings" and "list" or "settings") end })
    W.gear.Refresh(24); W.gear.frame:SetPoint("RIGHT", view.close, "LEFT", -4, 0)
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
function W.Show(page)
    if not view and not build() then return end
    if drawer then W.busy = true; drawer.Close(); W.busy = nil end
    W.page, W.top = page or "list", true
    W.sum = S.Summary()
    view.scroll:SetVerticalScroll(0)
    view.Open()
    W.Refresh()
end
function W.Toggle()
    if W.IsShown() then view.Close() else W.Show() end
end

-- For tests.
function W.Parts() return { list = list, drawer = drawer, menu = menu, tools = tools, foot = foot, rule = rule, text = text, form = form, ask = ask } end

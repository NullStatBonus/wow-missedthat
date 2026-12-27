-- The settings page "On screen": where and how the shared notices of LibThatThat show.
-- LibThatThat owns these settings and shares them with every addon that joined. This page only calls it.
local _, ns = ...
local L, S = ns.L, ns.Store
local CATEGORY, URGENCY = ns.Window.CATEGORY, ns.Window.URGENCY
local N = {}
ns.OnScreen = N

local ME = "MissedThat"
local open, addon = {}, nil -- [category] = true: its choices are shown. addon: the one the player picked.
local sampler, samplerLib, before, after
local samples = {} -- [key] = true: the samples that were sent. Only these are withdrawn, never a real toast.
-- before: the groups as they were before the last quick layout. after: a mark of what it made.
-- One group apart from the rest, where the player looks in a fight or far from it.
local LAYOUTS = {
    center = { categories = { "combat" }, spot = { point = "CENTER", x = 0, y = 150 } },
    corner = { categories = { "loot", "money" }, spot = { point = "BOTTOMRIGHT", x = -40, y = 200 } },
}

-- Redraws the page when it is open.
local function refresh()
    local O = ns.Settings
    if O.window and O.window.id == "screen" and O.window.frame:IsShown() then O.window.Refresh() end
end

-- Join once, after the saved data is there. LibThatThat writes only to notices in it.
function N.Join()
    if N.handle then return end
    local lib = ns.LTTProvider(21, "NoticeSettings")
    N.handle = lib and lib.NoticeSettings(ME, { saved = S.account, changed = refresh })
end

function N.Get()
    local all = N.handle and N.handle.Get()
    -- MissedThat could not save a change either.
    if all and S.newer == "account" then all.readOnly = true end
    if all then all.mutedSamples = (all.sources[ME] or {}).muted; all.sources[ME] = nil end -- it sends only samples
    return all
end

local CALL = { display = "SetDisplay", category = "SetCategory", addon = "SetAddon" }
-- fields: what changes. false removes a choice.
function N.Set(kind, id, fields)
    local all, ok = N.Get()
    if all and not all.readOnly then
        if kind == "look" then ok = N.handle.SetLook(fields) else ok = N.handle[CALL[kind]](id, fields) end
    end
    if not ok then return false, L["These settings cannot be changed now."] end
    return true
end

-- The display of a category, or nil for the one that all others share.
local function placeOf(all, category)
    local id = (all.categories[category] or {}).display
    return all.displays[id] and id or nil
end
-- The categories that share a display, also those that only another addon knows.
local function users(all, id, but)
    local names = {}
    for c in pairs(all.categories) do if c ~= but and placeOf(all, c) == id then names[#names + 1] = CATEGORY[c] or c end end
    table.sort(names)
    return names
end
local function with(names) return L["With %s"]:format(table.concat(names, ", ")) end

-- The highest urgency that the player allows, or nil without a limit.
function N.Limit(category)
    local maximum = (N.Get().categories[category] or {}).maximum
    if not maximum or maximum == "emergency" then return nil end
    return maximum == "very_low" and L["Very low only"] or L["Up to %s"]:format(URGENCY[maximum])
end

-- Whether an addon sends shared notices, and so says itself what is worth a toast.
function N.Speaks(id)
    local all = id and N.Get()
    return all ~= nil and all.sources[id] ~= nil
end

-- What MissedThat itself sends: samples, and lines that the player wants as toasts. Neither is saved again.
function N.Source()
    -- Another addon can bring a newer library while we run.
    local lib = ns.LTTProvider(21, "RegisterNotices")
    if sampler and lib == samplerLib then return sampler end
    samplerLib, samples = lib, {}
    sampler = lib and lib.RegisterNotices(ME, { title = ME, saved = S.account, category = "other", temporary = true }) or nil
    return sampler
end

local function withdraw()
    for key in pairs(samples) do sampler.Cancel(key) end
    samples = {}
end

-- Shows a sample in each group, or only in the group of one category. MissedThat never saves it.
function N.Sample(only)
    local all, sent = N.Get(), {}
    local seen = false
    if not N.Source() then return false end
    withdraw() -- an old sample would follow its category to another group
    local list = { unpack(ns.CATEGORIES) }
    for c in pairs(all.categories) do if not CATEGORY[c] and placeOf(all, c) then list[#list + 1] = c end end
    for _, c in ipairs(list) do
        local id = placeOf(all, c) or "*all"
        if not sent[id] and (not only or c == only) and not (all.categories[c] or {}).muted then
            sent[id] = true
            samples["sample." .. id] = true
            local ok, muted = sampler.Send({ type = "sample", key = "sample." .. id, urgency = "very_low", duration = 8, category = c, title = L["Sample notice"],
                detail = id ~= "*all" and table.concat(users(all, id), ", ") or next(all.displays) and L["All other categories"] or L["All categories"] })
            seen = seen or ok and not muted
        end
    end
    return seen
end

function N.Place(category, to)
    local all = N.Get()
    if all.readOnly then return false, L["These settings cannot be changed now."] end
    local old, made = placeOf(all, category), nil
    if to == "*new" then
        if old and #users(all, old, category) == 0 then return true end
        to = category
        local n = 1
        while all.displays[to] do n = n + 1; to = category .. n end
        if not N.handle.SetDisplay(to, {}) then return false, L["These settings cannot be changed now."] end -- LibThatThat finds a free place
        made = to
    end
    local ok, why = N.Set("category", category, { display = to ~= "*all" and to or false })
    -- The place that is not used now goes away.
    local left = made
    if ok then left = old ~= to and old or nil end
    if left and #users(N.Get(), left) == 0 then N.handle.SetDisplay(left, nil) end
    if ok then
        withdraw()
        ns.Report("screen.place", category .. (to == "*all" and " shared" or " own"))
        if to ~= "*all" then N.Sample(category) end
    end
    refresh()
    return ok, why
end

-- The quick layout that matches the groups now, or nil.
function N.Layout()
    local all = N.Get()
    for _, source in pairs(all.sources) do if source.detached then return nil end end
    local id, display = next(all.displays)
    if not id then return "one" end
    if next(all.displays, id) then return nil end
    for name, layout in pairs(LAYOUTS) do
        local same = #users(all, id) == #layout.categories
        for _, c in ipairs(layout.categories) do same = same and placeOf(all, c) == id end
        for k, v in pairs(layout.spot) do same = same and display[k] == v end
        if same then return name end
    end
end

-- Says which groups there are, and which profile each addon that had its own place uses.
local function mark(all, old)
    local out = {}
    for c, mine in pairs(all.categories) do if mine.display then out[#out + 1] = c .. "=" .. mine.display end end
    for id, source in pairs(all.sources) do if source.detached then out[#out + 1] = id end end
    for id, source in pairs(old.sources) do
        if source.detached then out[#out + 1] = id .. "@" .. tostring((all.sources[id] or {}).scope) end
    end
    table.sort(out)
    return table.concat(out, "\n")
end

-- Changes only the groups. Mutes and limits stay, and the player can undo it.
function N.Arrange(name)
    local all, layout = N.Get(), LAYOUTS[name]
    local ok, why = N.Reset()
    if not ok then return ok, why end
    before = all
    if layout then
        local id = layout.categories[1]
        N.handle.SetDisplay(id, layout.spot)
        for _, c in ipairs(layout.categories) do N.handle.SetCategory(c, { display = id }) end
    end
    after = mark(N.Get(), before)
    ns.Report("screen.layout", N.Layout() or "other")
    N.Sample()
    refresh()
    return true
end
-- Not after a newer choice, which undo would lose.
function N.CanUndo() return before ~= nil and mark(N.Get(), before) == after end
function N.Undo()
    local all = before
    if not N.CanUndo() or not N.Reset() then return false end
    for id, display in pairs(all.displays) do N.handle.SetDisplay(id, display) end
    for c, mine in pairs(all.categories) do if mine.display then N.handle.SetCategory(c, { display = mine.display }) end end
    for id, source in pairs(all.sources) do if source.detached then N.handle.SetAddon(id, { detached = true }) end end
    before = nil
    refresh()
    return true
end

function N.Toggle(category) open[category] = not open[category] or nil; refresh() end
function N.Move(id) return N.handle.Move(id) end
function N.Reset()
    local ok, why = N.handle.Reset()
    if ok then withdraw() end
    return ok, why
end
function N.CanOpen() return N.handle ~= nil and type(N.handle.OpenSettings) == "function" end
function N.OpenShared() return N.handle.OpenSettings() end

local function locked() return N.Get().readOnly and L["Update MissedThat to change this."] or nil end
local function fighting() return locked() or InCombatLockdown() and L["You cannot move notices in combat."] or nil end

-- Fills the same table again, because a list keeps the one it was made with.
local function fill(list, new)
    for i = #list, 1, -1 do list[i] = nil end
    for i, item in ipairs(new) do list[i] = item end
    return list
end

local function percent(key, title, low, high, get, set, visible, reset)
    return { kind = "range", fieldKey = key, title = title, min = low, max = high, step = 5, unit = "%", exact = true, visible = visible, disabled = locked, reset = reset,
        get = function() return math.floor(get() * 100 + 0.5) end, set = function(v) return set(v / 100) end }
end

local BLACK = { 0, 0, 0 }
-- The rest of the look. own: a group can go back to what counts for all.
local function tones(prefix, read, write, visible, own)
    -- Another addon can bring a library that lacks these.
    local function known() return N.Get().textOpacity ~= nil and (not visible or visible()) end
    local function item(key, title)
        return percent(prefix .. key, title, 0, 100, function() return read(key) or 1 end, function(v) return write({ [key] = v }) end, known, own and function() return write({ [key] = false }) end)
    end
    return item("textOpacity", L["Text opacity"]), item("iconOpacity", L["Icon opacity"]),
        { kind = "color", pick = true, fieldKey = prefix .. "color", title = L["Background color"], visible = known, disabled = locked, reset = own and function() return write({ color = false }) end,
            get = function() return read("color") or BLACK end, set = function(v) return write({ color = { v[1], v[2], v[3] } }) end }
end

local function limits()
    local out = { { id = "emergency", title = L["No limit"] } }
    for i = #ns.URGENCY - 1, 1, -1 do
        local id = ns.URGENCY[i]
        out[#out + 1] = { id = id, title = id == "very_low" and L["Very low only"] or L["Up to %s"]:format(URGENCY[id]) }
    end
    return out
end

-- The groups that a category can join, and the one it is in.
local function groups(places, c)
    local all = N.Get()
    local now = placeOf(all, c)
    local alone = now and #users(all, now, c) == 0
    local list = {}
    for id in pairs(all.displays) do
        local names = users(all, id, c)
        if #names > 0 then list[#list + 1] = { id = id, title = with(names) } end
    end
    table.sort(list, function(a, b) return a.title < b.title end)
    table.insert(list, 1, { id = "*all", title = L["With the others"] })
    table.insert(list, 2, { id = "*new", title = L["Own toast group"] })
    fill(places, list)
    return alone and "*new" or now or "*all"
end

local GROUP, SHOWN = 170, 116
-- One line for each category: its name opens more, its group and its mute are always there.
local function categoryRow(parent, c)
    local make = assert(ns.LTTProvider(20, "NewControl")).NewControl
    local frame, places = CreateFrame("Frame", nil, parent), {}
    local now = groups(places, c)
    local name = { kind = "disclosure", title = CATEGORY[c], get = function() return open[c] == true end, set = function() N.Toggle(c) end }
    local row = { frame = frame, name = assert(make(frame, name)),
        group = assert(make(frame, { kind = "dropdown", title = L["Toast group"], choices = places, disabled = locked,
            get = function() return now end, set = function(to) N.Place(c, to) end })),
        shown = assert(make(frame, { kind = "toggle", title = L["On screen"], disabled = locked,
            get = function() return not (N.Get().categories[c] or {}).muted end, set = function(on) N.Set("category", c, { muted = not on }); refresh() end })) }
    function row.Refresh(width)
        local limit, wide = N.Limit(c), width >= 440
        now = groups(places, c)
        name.title = limit and L["%s: %s"]:format(CATEGORY[c], limit) or CATEGORY[c]
        local left = wide and width - GROUP - SHOWN - 12 or width
        local high = row.name.Refresh(left)
        local y = wide and 0 or high + 4
        local low = math.max(row.group.Refresh(wide and GROUP or width - SHOWN - 6), row.shown.Refresh(SHOWN))
        row.name.frame:SetPoint("TOPLEFT")
        row.group.frame:SetPoint("TOPLEFT", wide and left + 6 or 0, -y)
        row.shown.frame:SetPoint("TOPLEFT", width - SHOWN, -y)
        return math.max(high, y + low)
    end
    return row
end

local function categoryItems(items, c)
    local function display() local all = N.Get(); return all.displays[placeOf(all, c)] end
    local function id() return placeOf(N.Get(), c) end
    local function opened() return open[c] == true end
    local function apart() return opened() and display() ~= nil end
    local function add(item) items[#items + 1] = item end
    -- A group follows the main size and background until it gets its own.
    local function look(key, title, low, high)
        add(percent(c .. "." .. key, title, low, high, function() return (display() or {})[key] or N.Get()[key] end,
            function(v) return N.Set("display", id(), { [key] = v }) end, apart, function() return N.Set("display", id(), { [key] = false }) end))
    end
    add({ fieldKey = c, create = function(parent) return categoryRow(parent, c) end })
    look("scale", L["Size"], 50, 200)
    look("opacity", L["Background opacity"], 0, 100)
    for _, item in ipairs({ tones(c .. ".", function(key)
        local mine = display() or {}
        -- Icons follow the text of their group until they get their own opacity.
        return mine[key] or key == "iconOpacity" and mine.textOpacity or N.Get()[key]
    end, function(fields) return N.Set("display", id(), fields) end, apart, true) }) do add(item) end
    -- LibThatThat shows 3 in a group without an own number, whatever the main group has.
    add({ kind = "range", fieldKey = c .. ".rows", title = L["Most notices at once"], min = 1, max = 20, step = 1, exact = true, visible = apart, disabled = locked,
        get = function() return (display() or {}).rows or 3 end, set = function(v) return N.Set("display", id(), { rows = v }) end,
        reset = function() return N.Set("display", id(), { rows = false }) end })
    add({ kind = "choice", fieldKey = c .. ".maximum", title = L["Urgency limit"], choices = limits(), visible = opened, disabled = locked,
        get = function() return (N.Get().categories[c] or {}).maximum or "emergency" end, set = function(v) return N.Set("category", c, { maximum = v ~= "emergency" and v or false }) end })
    add({ actions = { { title = L["Move on screen"], disabled = fighting, run = function() N.Move(id()) end } }, visible = apart })
end

local function addonItems(items)
    local addons, categories = { { id = "*none", title = "-" } }, { { id = "*sent", title = "-" } }
    -- The addons that joined, by title. The first one is picked until the player picks another.
    local function pick()
        local all, list = N.Get(), {}
        for id, source in pairs(all.sources) do list[#list + 1] = { id = id, title = source.title } end
        table.sort(list, function(a, b) if a.title ~= b.title then return a.title < b.title end return a.id < b.id end)
        if #list == 0 then addon = nil; return "*none" end
        fill(addons, list)
        if not addon or not all.sources[addon] then addon = list[1].id end
        return addon
    end
    local function mine() return pick() ~= "*none" and N.Get().sources[addon] or {} end
    local function some() return pick() ~= "*none" end
    -- A row that was drawn for another addon or profile must not write to this one.
    local function scope() return pick() .. "\n" .. tostring(mine().scope) end
    local function add(item) items[#items + 1] = item end
    add({ heading = L["By addon"], rule = true, visible = some })
    add({ kind = "choice", fieldKey = "addon", title = L["Addon"], choices = addons, visible = some, get = pick, set = function(id) addon = id; refresh() end })
    add({ kind = "check", fieldKey = "addon.shown", title = L["Show on screen"], visible = some, disabled = locked, scope = scope,
        get = function() return not mine().muted end, set = function(on) return N.Set("addon", addon, { muted = not on }) end })
    add({ kind = "choice", fieldKey = "addon.category", title = L["Category"], choices = categories, visible = some, disabled = locked, scope = scope,
        get = function()
            local sent = mine().defaultCategory
            local list = { { id = "*sent", title = L["%s (chosen by the addon)"]:format(CATEGORY[sent] or sent or "") } }
            for _, c in ipairs(ns.CATEGORIES) do list[#list + 1] = { id = c, title = CATEGORY[c] } end
            local now = mine().category
            if now and not CATEGORY[now] then list[#list + 1] = { id = now, title = now } end
            fill(categories, list)
            return now or "*sent"
        end,
        set = function(c) return N.Set("addon", addon, { category = c ~= "*sent" and c or false }) end })
    add({ actions = { { title = L["More choices for each addon"], run = N.OpenShared } }, visible = function() return (some() or N.Get().mutedSamples == true) and N.CanOpen() end })
end

-- How many addons and kinds of line the player wants as toasts.
function N.Chosen()
    local n = 0
    for _, scope in ipairs({ "addon", "like" }) do
        for _, rule in pairs(S.account.rules[scope]) do if rule.toast == true then n = n + 1 end end
    end
    return n
end

function N.Items()
    N.Join()
    local about = { description = L["Notices that addons send through LibThatThat show here. Lines from chat show here too, when MissedThat has a clear reason or you turned on their toast."] }
    if not N.Get() then return { about, { description = L["Update LibThatThat to place notices on the screen."] } } end
    local function get(key) return function() return N.Get()[key] end end
    local function set(key) return function(v) return N.Set("look", nil, { [key] = v }) end end
    local items = {
        about,
        { description = L["None of your addons sends shared notices yet. What you choose here counts once one does."], visible = function() return next(N.Get().sources) == nil end },
        { description = L["A newer version saved these settings. You can see them here, but not change them. Update MissedThat to change them."],
            visible = function() return N.Get().readOnly end },
        percent("scale", L["Size"], 50, 200, get("scale"), set("scale")),
        { actions = { { title = L["Move on screen"], disabled = fighting, run = function() N.Move() end }, { title = L["Show a sample"], run = function() N.Sample() end },
            { title = L["Reset position"], disabled = locked, run = function() N.Set("look", nil, { point = false, x = false, y = false }) end } } },
        { description = L["Samples and toasts from chat are muted. Press More choices for each addon and turn off Mute for MissedThat."], visible = function() return N.Get().mutedSamples == true end },
        { heading = L["Lines from chat"], rule = true },
        { kind = "check", fieldKey = "toasts", title = L["Show lines from chat as toasts"], disabled = locked,
            get = function() return not S.account.noToasts end, set = function(on) S.account.noToasts = not on or nil; return true end },
        { kind = "check", fieldKey = "toasts.auto", title = L["Choose toasts for me"], visible = function() return not S.account.noToasts end, disabled = locked,
            get = function() return not S.account.noAutoToasts end, set = function(on) S.account.noAutoToasts = not on or nil; return true end },
        { description = L["Shows lines that usually come with something in the game, such as loot, a quest or your group, and what an addon says for the first time at login. The same addon and reason show at most once in 5 minutes. Guesses, replies, errors and routine lines stay in the history only."],
            visible = function() return not S.account.noToasts and not S.account.noAutoToasts end },
        { description = L["Press Toast beside a line in the history to turn its toast on or off."] },
        { actions = { { title = L["See what I chose"], run = function() ns.Window.Show(); ns.Window.Find({ toast = true }) end } }, visible = function() return N.Chosen() > 0 end },
        { heading = L["Quick layouts"], rule = true },
        { fieldKey = "layouts", create = function(parent)
            return assert(ns.LTTProvider(20, "NewChoiceCards")).NewChoiceCards(parent, {
                { id = "one", title = L["One group"], description = L["Everything together"] },
                { id = "center", title = L["Combat in the center"], description = L["The rest in the main group"] },
                { id = "corner", title = L["Quiet corner"], description = L["Loot and sales at the side"] },
            }, function(id) return N.Layout() == id, locked() end, N.Arrange)
        end },
        { actions = { { title = L["Undo the quick layout"], disabled = locked, run = N.Undo } }, visible = N.CanUndo },
        { fieldKey = "categories", create = function(parent)
            local row = assert(ns.LTTProvider(20, "NewSectionHeading")).NewSectionHeading(parent)
            function row.Refresh(width)
                local all, apart, muted = N.Get(), 0, 0
                for _, c in ipairs(ns.CATEGORIES) do
                    if placeOf(all, c) then apart = apart + 1 end
                    if (all.categories[c] or {}).muted then muted = muted + 1 end
                end
                return row.Render(width, apart + muted > 0 and L["By category (%d separate, %d muted)"]:format(apart, muted) or L["By category"], true)
            end
            return row
        end },
        { description = L["Muted notices are still saved. Find them in the history with Show hidden."] },
    }
    for _, c in ipairs(ns.CATEGORIES) do categoryItems(items, c) end
    for _, item in ipairs({
        { heading = L["Stack"], rule = true },
        { kind = "range", fieldKey = "rows", title = L["Most notices at once"], min = 1, max = 20, step = 1, exact = true, disabled = locked, get = get("rows"), set = set("rows") },
        { kind = "choice", fieldKey = "grow", title = L["Stack direction"], disabled = locked,
            choices = { { id = "auto", title = L["Automatic"] }, { id = "up", title = L["Up"] }, { id = "down", title = L["Down"] } },
            get = function() return N.Get().grow or "auto" end, set = function(v) return N.Set("look", nil, { grow = v ~= "auto" and v or false }) end },
        percent("opacity", L["Background opacity"], 0, 100, get("opacity"), set("opacity")),
        tones("", function(key) return N.Get()[key] end, function(fields) return N.Set("look", nil, fields) end),
    }) do items[#items + 1] = item end
    addonItems(items)
    return items
end

-- Moving is not possible in a fight.
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_REGEN_DISABLED"); frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", refresh)

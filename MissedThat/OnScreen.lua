-- The settings page "On screen": where and how the shared notices of LibThatThat show.
-- LibThatThat owns these settings and shares them with every addon that joined. This page only calls it.
local _, ns = ...
local L, S = ns.L, ns.Store
local CATEGORY, URGENCY = ns.Window.CATEGORY, ns.Window.URGENCY
local N = {}
ns.OnScreen = N

local ME = "MissedThat"
ns.ICON = "Interface\\AddOns\\MissedThat\\Media\\icon.tga" -- also for the settings window and the minimap button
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
    sampler = lib and lib.RegisterNotices(ME, { title = ME, icon = ns.ICON, saved = S.account, category = "other", temporary = true }) or nil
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

-- Says which groups there are and all that the player can change in them, and which profile each addon that had its own place uses.
local function mark(all, old)
    local out = {}
    for id, display in pairs(all.displays) do
        out[#out + 1] = id
        for key, v in pairs(display) do out[#out + 1] = id .. "." .. key .. "=" .. (type(v) == "table" and table.concat(v, ",") or tostring(v)) end
    end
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

-- What a group can have for itself. False takes it back: then it looks like the main group.
local LOOK = { "rows", "grow", "scale", "color", "opacity", "textOpacity", "iconOpacity" }
local function plain() local out = {}; for _, key in ipairs(LOOK) do out[key] = false end; return out end
local function free() return { point = false, x = false, y = false } end -- LibThatThat finds a place

-- The standard rows and buttons for the look of one group.
-- o: mine() = what the group has, write(fields), visible, scope, disabled, sample, move, place, locks = the group can be locked.
local function lookRow(key, o)
    local lib = ns.LTTProvider(21, "NewLookSettings")
    if not lib then return nil end -- another addon can bring a library without it
    local fields = { unpack(LOOK) }
    if o.locks then fields[#fields + 1] = "locked" end
    return { fieldKey = key, visible = o.visible, create = function(parent, reflow)
        return assert(lib.NewLookSettings(parent, reflow, { strings = L, fields = fields, scope = o.scope, disabled = o.disabled,
            get = function(name)
                local mine = o.mine()
                if name == "locked" then return mine.locked == true end
                if name == "rows" then return mine.rows or 3 end -- LibThatThat does not take the number of the main group
                if mine[name] ~= nil then return mine[name] end
                -- Icons follow the text of their group until they get their own opacity.
                if name == "iconOpacity" and mine.textOpacity then return mine.textOpacity end
                return N.Get()[name]
            end,
            set = function(name, value) if value == nil then value = false end; return o.write({ [name] = value }) end,
            sample = o.sample, move = o.move, resetPosition = o.place, defaults = function() o.write(plain()); refresh() end }))
    end }
end

-- The same levels as in the settings of LibThatThat.
local function limits()
    local out = { { id = "emergency", title = L["No limit"] } }
    for i = #ns.URGENCY - 1, 1, -1 do out[#out + 1] = { id = ns.URGENCY[i], title = URGENCY[ns.URGENCY[i]] } end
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
    table.insert(list, 2, { id = "*new", title = L["Own group"] })
    fill(places, list)
    return alone and "*new" or now or "*all"
end

local GROUP, SHOWN = 170, 140
-- One line for each category: its name opens more, its group and its mute are always there.
local function categoryRow(parent, c)
    local make = assert(ns.LTTProvider(20, "NewControl")).NewControl
    local frame, places = CreateFrame("Frame", nil, parent), {}
    local now = groups(places, c)
    local name = { kind = "disclosure", title = CATEGORY[c], get = function() return open[c] == true end, set = function() N.Toggle(c) end }
    local row = { frame = frame, name = assert(make(frame, name)),
        group = assert(make(frame, { kind = "dropdown", title = L["Group"], choices = places, disabled = locked,
            get = function() return now end, set = function(to) N.Place(c, to) end })),
        shown = assert(assert(ns.LTTProvider(20, "NewFieldRow")).NewFieldRow(frame, { kind = "check", title = L["Show on screen"], disabled = locked,
            get = function() return not (N.Get().categories[c] or {}).muted end, set = function(on) N.Set("category", c, { muted = not on }); refresh() end })) }
    function row.Refresh(width)
        local limit, wide = N.Limit(c), width >= 440
        now = groups(places, c)
        name.title = limit and L["%s: %s"]:format(CATEGORY[c], limit) or CATEGORY[c]
        local left = wide and width - GROUP - SHOWN - 12 or width
        local high = row.name.Refresh(left)
        local y = wide and 0 or high + 4
        local low = math.max(row.group.Refresh(wide and GROUP or width - SHOWN - 6), row.shown.Layout(SHOWN))
        row.name.frame:SetPoint("TOPLEFT")
        row.group.frame:SetPoint("TOPLEFT", wide and left + 6 or 0, -y)
        row.shown.frame:SetPoint("TOPLEFT", width - SHOWN, -y)
        return math.max(high, y + low)
    end
    return row
end

local function categoryItems(items, c)
    local function id() return placeOf(N.Get(), c) end
    local function display() return N.Get().displays[id()] end
    local function opened() return open[c] == true end
    local function write(fields) return N.Set("display", id(), fields) end
    items[#items + 1] = { fieldKey = c, create = function(parent) return categoryRow(parent, c) end }
    items[#items + 1] = { kind = "choice", fieldKey = c .. ".maximum", title = L["Highest level"], choices = limits(), visible = opened, disabled = locked,
        get = function() return (N.Get().categories[c] or {}).maximum or "emergency" end, set = function(v) return N.Set("category", c, { maximum = v ~= "emergency" and v or false }) end }
    items[#items + 1] = lookRow(c .. ".look", { locks = true, visible = function() return opened() and id() ~= nil end, scope = id, disabled = locked,
        mine = function() return display() or {} end, write = write,
        sample = function() N.Sample(c) end, move = function() N.Move(id()) end, place = function() write(free()) end })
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
    add({ heading = L["By addon"], visible = some })
    add({ kind = "choice", fieldKey = "addon", title = L["Addon"], choices = addons, visible = some, get = pick, set = function(id) addon = id; refresh() end })
    add({ kind = "check", fieldKey = "addon.shown", title = L["Show on screen"], visible = some, disabled = locked, scope = scope,
        get = function() return not mine().muted end, set = function(on) return N.Set("addon", addon, { muted = not on }) end })
    add({ kind = "choice", fieldKey = "addon.maximum", title = L["Highest level"], choices = limits(), visible = some, disabled = locked, scope = scope,
        get = function() return mine().maximum or "emergency" end, set = function(v) return N.Set("addon", addon, { maximum = v ~= "emergency" and v or false }) end })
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
    -- The own group belongs to the profile of that addon, which a newer version can have saved.
    local function fixed() return locked() or mine().readOnly and L["These settings cannot be changed now."] or nil end
    local function write(fields) return N.Set("addon", addon, fields) end
    add({ kind = "check", fieldKey = "addon.own", title = L["Show in its own group"], help = L["Gives this addon its own place and look."], disabled = fixed, scope = scope,
        visible = function() return some() and not mine().temporary end, get = function() return mine().detached == true end,
        set = function(on) return write({ detached = on }) end })
    local full = type(N.handle.MoveAddon) == "function" -- a library without it cannot move or lock the group from here
    add(lookRow("addon.look", { locks = full, visible = function() return some() and mine().detached == true end, scope = scope, disabled = fixed, mine = mine, write = write,
        sample = full and function() N.handle.SampleAddon(addon) end or nil, move = full and function() N.handle.MoveAddon(addon) end or nil,
        place = full and function() write(free()) end or nil }))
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

-- How many categories have their own group, and how many are muted.
local function split()
    local all, apart, muted = N.Get(), 0, 0
    for _, c in ipairs(ns.CATEGORIES) do
        if placeOf(all, c) then apart = apart + 1 end
        if (all.categories[c] or {}).muted then muted = muted + 1 end
    end
    return apart, muted
end

-- Whether the Notices tab can be offered: it changes the main group, also for other addons.
function N.Tunable()
    local all, source = N.Get(), N.Source()
    return all ~= nil and not all.readOnly and source ~= nil and type(source.SettingsTab) == "function"
end

function N.OpenNotices() ns.Settings.Open("appearance", "notices") end

function N.Items()
    N.Join()
    local about = { description = L["Notices that addons send through LibThatThat show here. Lines from chat show here too, when MissedThat has a clear reason or you turned them on."] }
    if not N.Get() then return { about, { description = L["Update LibThatThat to place notices on the screen."] } } end
    local items = {
        about,
        { description = L["None of your addons sends shared notices yet. What you choose here counts once one does."], visible = function() return next(N.Get().sources) == nil end },
        { description = L["A newer version saved these settings. You can see them here, but not change them. Update MissedThat to change them."],
            visible = function() return N.Get().readOnly end },
        { actions = { { title = L["Open notice settings"], run = N.OpenNotices } }, visible = N.Tunable },
        { description = L["Samples and lines from chat are muted. Press More choices for each addon and turn off Mute for MissedThat."], visible = function() return N.Get().mutedSamples == true end },
        { heading = L["Lines from chat"] },
        { kind = "check", fieldKey = "toasts", title = L["Show lines from chat as notices"], disabled = locked,
            get = function() return not S.account.noToasts end, set = function(on) S.account.noToasts = not on or nil; return true end },
        { kind = "check", fieldKey = "toasts.auto", title = L["Choose notices for me"], help = L["Shows a line that comes with something in the game, such as loot, a quest or your group."], visible = function() return not S.account.noToasts end, disabled = locked,
            get = function() return not S.account.noAutoToasts end, set = function(on) S.account.noAutoToasts = not on or nil; return true end },
        { kind = "range", fieldKey = "toasts.time", title = L["Time on screen"], help = L["How long a line from chat stays, and urgent ones stay longer."], min = ns.Toasts.LEAST, max = ns.Toasts.LONGEST, step = 5, unit = "%", exact = true,
            visible = function() return not S.account.noToasts end, disabled = locked,
            get = ns.Toasts.Percent, set = function(p) S.account.noticeTime = p ~= 100 and p or nil; return true end },
        { description = L["The same addon and reason show at most once in 5 minutes. Guesses, replies, errors and routine lines stay in the history only."],
            visible = function() return not S.account.noToasts and not S.account.noAutoToasts end },
        { description = L["Press Notice on or Notice off beside a line in the history to change it."] },
        { actions = { { title = L["See what I chose"], run = function() ns.Window.Show(); ns.Window.Find({ toast = true }) end } }, visible = function() return N.Chosen() > 0 end },
        { heading = L["Quick layouts"] },
        { fieldKey = "layouts", create = function(parent)
            return assert(ns.LTTProvider(20, "NewChoiceCards")).NewChoiceCards(parent, {
                { id = "one", title = L["One group"], description = L["Everything together"] },
                { id = "center", title = L["Combat in the center"], description = L["The rest in the main group"] },
                { id = "corner", title = L["Quiet corner"], description = L["Loot and sales at the side"] },
            }, function(id) return N.Layout() == id, locked() end, N.Arrange)
        end },
        { actions = { { title = L["Undo the quick layout"], disabled = locked, run = N.Undo } }, visible = N.CanUndo },
        { heading = L["By category"] },
        ns.Settings.Live(function() return L["%d separate, %d muted"]:format(split()) end, function() local apart, muted = split(); return apart + muted > 0 end),
        { description = L["Muted notices are still saved. Find them in the history with Show hidden."] },
    }
    local at = 1
    while items[at].heading == nil do at = at + 1 end
    for i, item in ipairs(ns.CatchUp.Items()) do table.insert(items, at + i - 1, item) end
    for _, c in ipairs(ns.CATEGORIES) do categoryItems(items, c) end
    addonItems(items)
    return items
end

-- Moving is not possible in a fight.
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_REGEN_DISABLED"); frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", refresh)

-- The settings page "On screen": where and how the shared notices of LibThatThat show.
-- LibThatThat owns these settings and shares them with every addon that joined. This page only calls it.
local _, ns = ...
local L, S = ns.L, ns.Store
local CATEGORY, URGENCY = ns.Window.CATEGORY, ns.Window.URGENCY
local N = {}
ns.OnScreen = N

local open, addon = {}, nil -- [category] = true: its choices are shown. addon: the one the player picked.

-- Redraws the page when it is open.
local function refresh()
    local O = ns.Settings
    if O.window and O.window.id == "screen" and O.window.frame:IsShown() then O.window.Refresh() end
end

-- Join once, after the saved data is there. LibThatThat writes only to notices in it.
function N.Join()
    if N.handle then return end
    local lib = ns.LTTProvider(21, "NoticeSettings")
    N.handle = lib and lib.NoticeSettings("MissedThat", { saved = S.account, changed = refresh })
end

function N.Get()
    local all = N.handle and N.handle.Get()
    -- MissedThat could not save a change either.
    if all and S.newer == "account" then all.readOnly = true end
    return all
end

local CALL = { look = "SetLook", display = "SetDisplay", category = "SetCategory", addon = "SetAddon" }
local WHERE = { display = "displays", category = "categories", addon = "sources" }
-- fields: what changes. false removes a choice.
function N.Set(kind, id, fields)
    local all = N.Get()
    if not all or all.readOnly then return false, L["These settings cannot be changed now."] end
    local function call(values)
        if kind == "look" then return N.handle.SetLook(values) end
        return N.handle[CALL[kind]](id, values)
    end
    local values = {}
    for k, v in pairs(kind == "look" and all or all[WHERE[kind]][id] or {}) do values[k] = v end
    if kind == "category" and not URGENCY[values.maximum] then values.maximum = nil end -- a level of a later version
    for k, v in pairs(fields) do values[k] = v end
    local ok = call(values)
    if not ok then
        -- The first test builds of 1.0.21 replace all fields and do not know false. Remove this once 1.0.21 is embedded.
        for k, v in pairs(values) do if v == false and k ~= "muted" and k ~= "detached" then values[k] = nil end end
        ok = call(values)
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

-- One line that says what the player chose for a category.
function N.State(category)
    local all = N.Get()
    local mine, id, out = all.categories[category] or {}, placeOf(all, category), {}
    if mine.muted then return L["Muted"] end
    if id then
        local others = users(all, id, category)
        out[1] = #others > 0 and with(others) or L["Own place"]
    end
    if URGENCY[mine.maximum] and mine.maximum ~= "emergency" then out[#out + 1] = L["At most: %s"]:format(URGENCY[mine.maximum]) end
    return #out > 0 and table.concat(out, ". ") or L["With all others"]
end

function N.Place(category, to)
    local all = N.Get()
    if all.readOnly then return false, L["These settings cannot be changed now."] end
    local old, made = placeOf(all, category), nil
    if to == "*new" then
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
    if ok then ns.Report("screen.place", to == "*all" and "shared" or "own") end
    return ok, why
end

function N.Toggle(category) open[category] = not open[category] or nil; refresh() end
function N.Move(id) return N.handle.Move(id) end
function N.Reset()
    local ok, why = N.handle.Reset()
    if ok then ns.Report("screen.reset", true) end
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

local function percent(key, title, low, high, get, set, visible)
    return { kind = "range", fieldKey = key, title = title, min = low, max = high, step = 5, unit = "%", exact = true, visible = visible, disabled = locked,
        get = function() return math.floor(get() * 100 + 0.5) end, set = function(v) return set(v / 100) end }
end

local function limits()
    local out = { { id = "emergency", title = L["As sent"] } }
    for i = #ns.URGENCY - 1, 1, -1 do out[#out + 1] = { id = ns.URGENCY[i], title = URGENCY[ns.URGENCY[i]] } end
    return out
end

local function categoryItems(items, c)
    local function mine() return N.Get().categories[c] or {} end
    local function display() local all = N.Get(); return all.displays[placeOf(all, c)] end
    local function id() return placeOf(N.Get(), c) end
    local function shown() return open[c] == true and not mine().muted end
    local function placed() return shown() and display() ~= nil end
    local function own() return placed() and (display().scale ~= nil or display().opacity ~= nil) end
    local function add(item) items[#items + 1] = item end
    add({ create = function(parent)
        local o = { kind = "disclosure", title = CATEGORY[c], get = function() return open[c] == true end, set = function() N.Toggle(c) end }
        local control = assert(ns.LTTProvider(20, "NewControl").NewControl(parent, o))
        return { frame = control.frame, Refresh = function(width)
            o.title = L["%s: %s"]:format(CATEGORY[c], N.State(c))
            return control.Refresh(width)
        end }
    end })
    add({ kind = "check", fieldKey = c .. ".shown", title = L["Show on screen"], help = L["Muted notices are still saved. Find them in the history with Show hidden."], disabled = locked,
        visible = function() return open[c] == true end,
        get = function() return not mine().muted end, set = function(on) return N.Set("category", c, { muted = not on }) end })
    local places = { { id = "*all", title = L["With all others"] } }
    local function where()
        local all = N.Get()
        local now = placeOf(all, c)
        local alone = now and #users(all, now, c) == 0
        local list = { { id = "*all", title = L["With all others"] }, { id = "*new", title = L["Own place"] } }
        for other in pairs(all.displays) do
            local names = users(all, other, c)
            if #names > 0 then list[#list + 1] = { id = other, title = with(names) } end
        end
        table.sort(list, function(a, b)
            local x, y = a.id == "*all" and 1 or a.id == "*new" and 2 or 3, b.id == "*all" and 1 or b.id == "*new" and 2 or 3
            if x ~= y then return x < y end
            return a.title < b.title
        end)
        fill(places, list)
        return alone and "*new" or now or "*all"
    end
    add({ kind = "choice", fieldKey = c .. ".where", title = L["Where"], choices = places, visible = shown, disabled = locked, get = where, set = function(to) return N.Place(c, to) end })
    add({ kind = "choice", fieldKey = c .. ".look", title = L["Look"], visible = placed, disabled = locked,
        choices = { { id = "all", title = L["Like all notices"] }, { id = "own", title = L["Its own"] } },
        get = function() return own() and "own" or "all" end,
        set = function(v)
            local all = N.Get()
            return N.Set("display", id(), v == "own" and { scale = all.scale, opacity = all.opacity } or { scale = false, opacity = false })
        end })
    add(percent(c .. ".scale", L["Size"], 50, 200, function() return (display() or {}).scale or N.Get().scale end, function(v) return N.Set("display", id(), { scale = v }) end, own))
    add(percent(c .. ".opacity", L["Background"], 0, 100, function() return (display() or {}).opacity or N.Get().opacity end, function(v) return N.Set("display", id(), { opacity = v }) end, own))
    add({ kind = "choice", fieldKey = c .. ".maximum", title = L["Highest urgency"], choices = limits(), visible = shown, disabled = locked,
        get = function() return URGENCY[mine().maximum] and mine().maximum or "emergency" end, set = function(v) return N.Set("category", c, { maximum = v ~= "emergency" and v or false }) end })
    add({ actions = { { title = L["Move"], disabled = fighting, run = function() N.Move(id()) end } }, visible = placed })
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
    local function fixed() return locked() or mine().readOnly and L["These settings cannot be changed now."] or nil end
    local function add(item) items[#items + 1] = item end
    add({ heading = L["By addon"], rule = true, visible = some })
    add({ kind = "choice", fieldKey = "addon", title = L["Addon"], choices = addons, visible = some, get = pick, set = function(id) addon = id; refresh() end })
    add({ kind = "check", fieldKey = "addon.shown", title = L["Show on screen"], visible = some, disabled = fixed, scope = scope,
        get = function() return not mine().muted end, set = function(on) return N.Set("addon", addon, { muted = not on }) end })
    add({ kind = "choice", fieldKey = "addon.category", title = L["Category"], choices = categories, visible = some, disabled = fixed, scope = scope,
        get = function()
            local sent = mine().defaultCategory
            local list = { { id = "*sent", title = L["As sent (%s)"]:format(CATEGORY[sent] or sent or "") } }
            for _, c in ipairs(ns.CATEGORIES) do list[#list + 1] = { id = c, title = CATEGORY[c] } end
            local now = mine().category
            if now and not CATEGORY[now] then list[#list + 1] = { id = now, title = now } end
            fill(categories, list)
            return now or "*sent"
        end,
        set = function(c) return N.Set("addon", addon, { category = c ~= "*sent" and c or false }) end })
    add({ actions = { { title = L["More choices for each addon"], run = N.OpenShared } }, visible = function() return some() and N.CanOpen() end })
end

function N.Items()
    N.Join()
    local about = { description = L["This page covers only notices that addons send through LibThatThat. Lines in chat stay where they are."] }
    if not N.Get() then return { about, { description = L["Update LibThatThat to place notices on the screen."] } } end
    local function get(key) return function() return N.Get()[key] end end
    local function set(key) return function(v) return N.Set("look", nil, { [key] = v }) end end
    local items = {
        about,
        { description = L["None of your addons sends shared notices yet. What you choose here counts once one does."], visible = function() return next(N.Get().sources) == nil end },
        { description = L["A newer version saved these settings. You can see them here, but not change them. Update MissedThat to change them."],
            visible = function() return N.Get().readOnly end },
        { heading = L["All notices"], rule = true },
        { kind = "range", fieldKey = "rows", title = L["How many show at once"], min = 1, max = 20, step = 1, exact = true, disabled = locked, get = get("rows"), set = set("rows") },
        { kind = "choice", fieldKey = "grow", title = L["More notices go"], disabled = locked,
            choices = { { id = "auto", title = L["Up or down, by position"] }, { id = "up", title = L["Up"] }, { id = "down", title = L["Down"] } },
            get = function() return N.Get().grow or "auto" end, set = function(v) return N.Set("look", nil, { grow = v ~= "auto" and v or false }) end },
        percent("scale", L["Size"], 50, 200, get("scale"), set("scale")),
        percent("opacity", L["Background"], 0, 100, get("opacity"), set("opacity")),
        { actions = { { title = L["Move"], disabled = fighting, run = function() N.Move() end },
            { title = L["Back to the top center"], disabled = locked, run = function() N.Set("look", nil, { point = false, x = false, y = false }) end } } },
        { heading = L["By category"], rule = true },
    }
    for _, c in ipairs(ns.CATEGORIES) do categoryItems(items, c) end
    addonItems(items)
    items[#items + 1] = { description = L["This puts all categories and addons back together. Mutes and limits stay."], visible = function() return N.Split() end }
    items[#items + 1] = { actions = { { title = L["Put everything back in one place"], disabled = locked, run = N.Reset } }, visible = function() return N.Split() end }
    return items
end

-- Whether anything shows apart from the rest.
function N.Split()
    local all = N.Get()
    if next(all.displays) then return true end
    for _, source in pairs(all.sources) do if source.detached and not source.readOnly then return true end end
    return false
end

-- Moving is not possible in a fight.
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_REGEN_DISABLED"); frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", refresh)

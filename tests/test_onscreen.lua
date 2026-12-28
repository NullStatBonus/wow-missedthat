-- The page "On screen", with the shared notices of the embedded LibThatThat.
local ct = ...
local strict = { failOnError = true }

local keys -- [fieldKey] = its place on the page
local function open(ctx)
    local O, lib = ctx.ns.Settings, LibStub("LibThatThat-1.0")
    local make = lib.NewFormPage
    lib.NewFormPage = function(host)
        if host.id == "screen" then keys = {}; for i, item in ipairs(host.items) do if item.fieldKey then keys[item.fieldKey] = i end end end
        return make(host)
    end
    ctx.advance(0.3); O.Open("screen"); ctx.advance(0.3)
    return ctx.ns.OnScreen, O
end
local function field(ctx, key)
    ctx.advance(0.3)
    local row = ctx.ns.Settings.window.form.rows[keys[key]]
    return row and row.frame:IsShown() and row or nil
end
-- What the player picks in a list.
local function pick(ctx, button, menu, title)
    button:Click(); ctx.advance(0.1)
    for _, b in ipairs(menu.buttons or menu.rows or {}) do
        if b:IsShown() and b.title:GetText():gsub("^%[.%] ", "") == title then b:Click(); ctx.advance(0.3); return end
    end
    local seen = {}
    for _, b in ipairs(menu.buttons or menu.rows or {}) do seen[#seen + 1] = tostring(b:IsShown()) .. ":" .. tostring(b.title:GetText()) end
    error("no choice " .. title .. " in " .. table.concat(seen, ", "))
end
local function choose(ctx, key, title) local row = field(ctx, key); pick(ctx, row.control, row.menu, title) end
-- The list and the switch in the row of a category.
local function group(ctx, c, title) local g = field(ctx, c).group; pick(ctx, g.buttons[1], g.menu, title) end
local function groupOf(ctx, c) return field(ctx, c).group.buttons[1].title:GetText() end
local function switch(ctx, c) field(ctx, c).shown.control:Click(); ctx.advance(0.3) end
local function layout(ctx, n) field(ctx, "layouts").buttons[n]:Click(); ctx.advance(0.3) end
-- What a player reads and clicks in the look of a group: find(row, title) is the smallest frame with that text.
local function find(row, title)
    local function look(f)
        for _, r in ipairs({ f:GetRegions() }) do if r:GetObjectType() == "FontString" and r:IsVisible() and r:GetText() == title then return f end end
        for _, c in ipairs({ f:GetChildren() }) do local got = c:IsVisible() and look(c); if got then return got end end
    end
    return row and look(row.frame) or nil
end
local function box(row, title)
    local function edit(f) for _, c in ipairs({ f:GetChildren() }) do local got = c:GetObjectType() == "EditBox" and c or edit(c); if got then return got end end end
    local f = assert(find(row, title), title); return edit(f)
end
local function value(ctx, key, title) return box(field(ctx, key), title):GetText() end
local function enter(ctx, key, title, text) local b = box(field(ctx, key), title); b:SetText(text); ctx.advance(0.1); b:GetScript("OnEnterPressed")(b); ctx.advance(0.3) end
local function press(ctx, key, title) assert(find(field(ctx, key), title), title):Click(); ctx.advance(0.3) end
-- The samples that were sent since the last call: [category] = detail.
local function samples(ctx)
    local lib, got = LibStub("LibThatThat-1.0"), {}
    local h = lib.ObserveNotices("Test", function(event, r) if r.type == "sample" and event ~= "cancelled" then got[r.category] = r.detail elseif r.type == "sample" then got[r.category] = nil end end)
    ctx.advance(0.1); h.Release(); return got
end
local function shown(ctx, words)
    for _, row in ipairs(ctx.ns.Settings.window.form.rows) do
        local label = row.title or row.frame
        local text = row.frame:IsShown() and label.GetText and label:GetText()
        if text and text:find(words, 1, true) then return true end
    end
end
local function join(id, category, saved) return assert(LibStub("LibThatThat-1.0").RegisterNotices(id, { title = id, saved = saved or {}, category = category })) end

ct.test("on screen: the look of all notices is saved for the account", strict, function(ctx)
    local N = open(ctx)
    ctx.eq(ctx.ns.Settings.window.id, "screen", "page"); ctx.ok(shown(ctx, "None of your addons"), "says that nothing sends yet")
    N.Set("look", nil, { rows = 5 }); N.Set("look", nil, { scale = 1.2 }); N.Set("look", nil, { grow = "up" })
    local all = N.Get()
    ctx.eq(all.rows, 5, "rows"); ctx.eq(all.scale, 1.2, "size"); ctx.eq(all.grow, "up", "direction")
    N.Set("look", nil, { grow = false }); ctx.eq(N.Get().grow, nil, "back to automatic"); ctx.eq(N.Get().rows, 5, "the rest stays")
    ctx.eq(MissedThatDB.notices.shared.rows, 5, "saved")
    for _, title in ipairs({ "Size", "Stack direction", "Show at once", "Move" }) do ctx.ok(not shown(ctx, title), title .. " is only on the Notices tab") end
    N.OpenNotices(); ctx.advance(0.3); local O = ctx.ns.Settings
    ctx.eq(O.window.id, "appearance", "the button leads there"); ctx.eq(O.tab, "notices", "to that tab"); ctx.ok(find(O.window, "Stack direction"), "with the look of the main group")
    O.Open("home"); O.Open("appearance"); ctx.eq(O.tab, nil, "later the page starts with its first tab")
end)

ct.test("on screen: a category gets its own group from the closed row, shares one, and goes back", strict, function(ctx)
    local N = open(ctx); join("KeepThat", "loot")
    ctx.eq(groupOf(ctx, "combat"), "With the others", "at first"); ctx.eq(field(ctx, "combat.maximum"), nil, "closed")
    group(ctx, "combat", "Own group")
    local all = N.Get(); local id = all.categories.combat.display
    ctx.ok(all.displays[id].point, "a free place"); ctx.eq(groupOf(ctx, "combat"), "Own group", "said")
    ctx.eq(samples(ctx).combat, "Combat", "a sample shows where"); ctx.eq(N.Place("combat", "*new"), true, "again"); ctx.eq(N.Get().categories.combat.display, id, "keeps its group")
    group(ctx, "loot", "With Combat")
    ctx.eq(N.Get().categories.loot.display, id, "shared"); ctx.eq(groupOf(ctx, "loot"), "With Combat", "said"); ctx.ok(find(ctx.ns.Settings.window, "2 separate, 0 muted"), "counted")
    group(ctx, "loot", "Own group"); ctx.ok(N.Get().categories.loot.display ~= id, "apart again")
    group(ctx, "loot", "With the others"); group(ctx, "combat", "With the others")
    ctx.eq(next(N.Get().displays), nil, "no empty group stays")
end)

ct.test("on screen: a group has its own size, or follows the main one", strict, function(ctx)
    local N = open(ctx); N.Toggle("combat"); ctx.eq(field(ctx, "combat.look"), nil, "no look without a group"); group(ctx, "combat", "Own group")
    local function display() local all = N.Get(); return all.displays[all.categories.combat.display] end
    local x = display().x
    N.Set("look", nil, { scale = 1.5 })
    ctx.eq(display().scale, nil, "follows"); ctx.eq(value(ctx, "combat.look", "Size"), "150", "and shows what it follows")
    enter(ctx, "combat.look", "Size", "80"); ctx.eq(display().scale, 0.8, "its own"); ctx.eq(N.Get().scale, 1.5, "only that group")
    press(ctx, "combat.look", "Default look"); ctx.eq(display().scale, nil, "follows again"); ctx.eq(display().x, x, "same place")
end)

ct.test("on screen: a category group can be locked, sampled and put back", strict, function(ctx)
    local N = open(ctx); N.Toggle("combat"); group(ctx, "combat", "Own group"); local id = N.Get().categories.combat.display
    local function display() return N.Get().displays[id] end
    local x, y = display().x, display().y
    samples(ctx); press(ctx, "combat.look", "Show sample"); ctx.eq(samples(ctx).combat, "Combat", "a sample")
    N.Set("display", id, { point = "CENTER", x = 11, y = 12 }); press(ctx, "combat.look", "Reset position")
    ctx.ok(display().x ~= 11 and display().y ~= 12, "a free place again")
    N.Set("display", id, { locked = true }); x, y = display().x, display().y; ctx.advance(0.3)
    press(ctx, "combat.look", "Reset position"); ctx.eq(display().x, x, "locked: stays"); ctx.eq(display().y, y, "locked: stays")
    ctx.eq(select(2, N.Move(id)), "locked", "and does not move"); press(ctx, "combat.look", "Default look"); ctx.eq(display().locked, true, "the look does not unlock it")
end)

ct.test("on screen: mute from the closed row, and the urgency limit", strict, function(ctx)
    local N = open(ctx); local src = join("SellThat", "money")
    N.Toggle("money"); choose(ctx, "money.maximum", "Low"); ctx.eq(N.Get().categories.money.maximum, "low", "limit")
    N.Toggle("money"); ctx.ok(field(ctx, "money").name.buttons[1].title:GetText():find("Sales and money: Up to Low", 1, true), "said in the closed row")
    switch(ctx, "money"); ctx.eq(N.Get().categories.money.muted, true, "muted"); ctx.eq(N.Get().categories.money.maximum, "low", "the limit stays")
    ctx.eq(select(2, src.Send({ type = "sold", title = "3 sold" })), "muted", "not shown"); ctx.ok(find(ctx.ns.Settings.window, "0 separate, 1 muted"), "counted")
    switch(ctx, "money"); ctx.ok(not N.Get().categories.money.muted, "shown again")
    N.Toggle("money"); choose(ctx, "money.maximum", "No limit"); ctx.eq(N.Get().categories.money.maximum, nil, "no limit")
end)

ct.test("on screen: quick layouts change only the groups, and can be undone", strict, function(ctx)
    local N = open(ctx); ctx.eq(N.Layout(), "one", "at first")
    N.Set("category", "loot", { muted = true }); N.Set("category", "combat", { maximum = "high" }); N.Set("look", nil, { point = "TOP", x = 50, y = -90 })
    group(ctx, "quests", "Own group"); local id = N.Get().categories.quests.display; N.Set("display", id, { scale = 1.4 })
    ctx.eq(N.Layout(), nil, "a layout of the player's own"); ctx.eq(N.CanUndo(), false, "nothing to undo")
    layout(ctx, 2); local all = N.Get()
    ctx.eq(N.Layout(), "center", "combat"); ctx.eq(all.displays[all.categories.combat.display].point, "CENTER", "in the center"); ctx.eq((all.categories.quests or {}).display, nil, "the rest together")
    ctx.eq(all.categories.loot.muted, true, "mutes stay"); ctx.eq(all.categories.combat.maximum, "high", "limits stay"); ctx.eq(all.x, 50, "the main group stays")
    local got = samples(ctx); ctx.eq(got.combat, "Combat", "a sample for combat"); ctx.eq(got.group, "All other categories", "and one for the rest")
    N.Undo(); all = N.Get()
    ctx.eq(all.displays[all.categories.quests.display].scale, 1.4, "the player's group is back"); ctx.eq(all.categories.combat.display, nil, "combat is not apart"); ctx.eq(N.CanUndo(), false, "once")
    layout(ctx, 3); all = N.Get(); ctx.eq(N.Layout(), "corner", "loot and sales"); ctx.eq(all.categories.loot.display, all.categories.money.display, "together")
    layout(ctx, 1); ctx.eq(N.Layout(), "one", "one group"); ctx.eq(next(N.Get().displays), nil, "none apart")
    group(ctx, "combat", "Own group"); ctx.eq(N.CanUndo(), false, "a newer choice ends the undo")
end)

ct.test("on screen: samples are never saved and MissedThat is not one of the addons", strict, function(ctx)
    local N, S = open(ctx), ctx.ns.Store
    ctx.advance(25); ctx.ns.Capture.Scan(); local count = #S.View({ hidden = true })
    ctx.eq(N.Sample(), true, "sent"); ctx.advance(30)
    ctx.eq(#S.View({ hidden = true }), count, "not saved"); ctx.eq(next(N.Get().sources), nil, "not listed"); ctx.ok(shown(ctx, "None of your addons"), "still says that no addon sends")
    for _, c in ipairs(ctx.ns.CATEGORIES) do N.Set("category", c, { muted = true }) end
    ctx.eq(N.Sample(), false, "nothing to show when all is muted")
end)

ct.test("on screen: another category for one addon, and its mute", strict, function(ctx)
    local N = open(ctx); ctx.eq(field(ctx, "addon"), nil, "no addon yet"); join("SellThat", "money"); join("KeepThat", "loot"); ctx.ns.Settings.window.Refresh()
    ctx.ok(not shown(ctx, "None of your addons"), "somebody sends"); choose(ctx, "addon", "SellThat"); choose(ctx, "addon.category", "Loot")
    ctx.eq(N.Get().sources.SellThat.category, "loot", "moved"); ctx.eq(N.Get().sources.KeepThat.category, nil, "only that one")
    field(ctx, "addon.shown").control:Click(); ctx.eq(N.Get().sources.SellThat.muted, true, "muted"); ctx.eq(N.Get().sources.SellThat.category, "loot", "the category stays")
    choose(ctx, "addon.category", "Sales and money (chosen by the addon)"); ctx.eq(N.Get().sources.SellThat.category, nil, "back")
end)

ct.test("on screen: moving a group, but not in a fight", strict, function(ctx)
    local N = open(ctx); group(ctx, "combat", "Own group")
    ctx.eq(N.Move(N.Get().categories.combat.display), true, "a sample to drag"); N.Reset()
    local real = InCombatLockdown; InCombatLockdown = function() return true end
    ctx.eq(select(2, N.Move()), "combat", "not in a fight"); InCombatLockdown = real
end)

ct.test("on screen: settings of a newer library are shown but not changed", { failOnError = true, savedVariables = { MissedThatDB = { version = 1, notices = { version = 99 } } } }, function(ctx)
    local N = open(ctx)
    ctx.eq(N.Get().readOnly, true, "read only"); ctx.ok(shown(ctx, "A newer version saved these settings"), "says why")
    ctx.eq(N.Set("look", nil, { rows = 5 }), false, "refused"); ctx.eq(MissedThatDB.notices.version, 99, "left alone")
end)

ct.test("on screen: a library without shared notices", strict, function(ctx)
    ctx.ns.OnScreen.handle = nil; LibStub("LibThatThat-1.0").NoticeSettings = nil
    local N = open(ctx)
    ctx.eq(N.Get(), nil, "nothing to read"); ctx.ok(shown(ctx, "Update LibThatThat"), "says so"); ctx.eq(field(ctx, "rows"), nil, "nothing to change")
end)

ct.test("on screen: a button opens the library's own window for each addon", strict, function(ctx)
    local N = open(ctx); join("SellThat", "money"); ctx.advance(0.3)
    ctx.ok(field(ctx, "addon"), "an addon that joins while the page is open appears"); ctx.eq(N.CanOpen(), true, "offered"); ctx.eq(N.OpenShared(), true, "opened")
    N.handle.OpenSettings = nil; ctx.eq(N.CanOpen(), false, "not with a library that lacks it")
end)

ct.test("on screen: a click on a row that was drawn for another addon changes nothing", strict, function(ctx)
    local N = open(ctx); join("KeepThat", "loot"); local gone = join("AAA", "money"); ctx.ns.Settings.window.Refresh()
    local check = field(ctx, "addon.shown").control; gone.Release(); check:Click()
    ctx.ok(not N.Get().sources.KeepThat.muted, "the other addon is not muted")
end)

ct.test("on screen: what other addons and later versions chose stays, and does not break the page", strict, function(ctx)
    local N = open(ctx); join("SellThat", "money")
    N.handle.SetDisplay("pets", {}); N.handle.SetCategory("pets", { display = "pets" }); N.handle.SetAddon("SellThat", { category = "crafting" })
    group(ctx, "combat", "With pets"); group(ctx, "combat", "With the others")
    ctx.ok(N.Get().displays.pets, "the place of another category stays")
    ctx.eq(field(ctx, "addon.category").control.title:GetText(), "crafting", "its name is shown")
    MissedThatDB.notices.shared.categories.combat = { maximum = "critical" }; MissedThatDB.notices.shared.revision = 1e6; MissedThatDB.notices.shared.changed = 9e9
    N.handle.Release(); N.handle = nil; N.Join(); ctx.ns.Settings.window.Refresh()
    ctx.eq(N.Limit("combat"), nil, "an unknown level counts as none")
    ctx.eq(N.Set("category", "combat", { muted = true }), true, "still possible"); ctx.eq(MissedThatDB.notices.shared.categories.combat.maximum, "critical", "and it stays saved")
end)

ct.test("on screen: nothing can be changed while MissedThat's own settings are from a newer version", { failOnError = true, savedVariables = { MissedThatDB = { version = 9 } } }, function(ctx)
    local N = open(ctx)
    ctx.ok(shown(ctx, "A newer version saved these settings"), "says why"); ctx.eq(N.Set("look", nil, { rows = 5 }), false, "refused")
    ctx.eq(groupOf(ctx, "combat"), "With the others", "still readable"); layout(ctx, 2); ctx.eq(N.Place("combat", "*new"), false, "no new place"); ctx.eq(next(N.Get().displays), nil, "none made")
end)

ct.test("on screen: undo is only there while nothing else changed the groups", strict, function(ctx)
    local N, lib = open(ctx), LibStub("LibThatThat-1.0")
    local src = assert(lib.RegisterNotices("SellThat", { title = "SellThat", saved = {}, category = "money", scope = "A" }))
    N.handle.SetAddon("SellThat", { detached = true }); layout(ctx, 2); ctx.eq(N.CanUndo(), true, "possible")
    src.SetScope("B"); ctx.eq(N.CanUndo(), false, "not for another profile"); ctx.eq(N.Undo(), false, "refused"); ctx.ok(not N.Get().sources.SellThat.detached, "that profile is left alone")
    src.SetScope("A"); N.Undo(); ctx.eq(N.Get().sources.SellThat.detached, true, "back in its own place")
    layout(ctx, 3); N.handle.SetAddon("SellThat", { detached = true }); ctx.eq(N.CanUndo(), false, "a newer choice in the library's window stays")
end)

ct.test("on screen: undo does not lose a newer place, look or lock of a group", strict, function(ctx)
    local N = open(ctx)
    for what, fields in pairs({ place = { point = "TOPLEFT", x = 30, y = -40 }, color = { color = { 0.1, 0.2, 0.3 } }, size = { scale = 1.3 }, lock = { locked = true } }) do
        layout(ctx, 1); layout(ctx, 2); ctx.eq(N.CanUndo(), true, what .. ": possible")
        ctx.ok(N.Set("look", nil, { scale = N.Get().scale == 1 and 1.1 or 1 })); ctx.eq(N.CanUndo(), true, what .. ": undo leaves the main group alone")
        local id = N.Get().categories.combat.display
        ctx.ok(N.Set("display", id, fields), what .. ": changed"); ctx.eq(N.CanUndo(), false, what .. ": not offered"); ctx.eq(N.Undo(), false, what .. ": refused")
        local mine = N.Get().displays[id]
        for key, v in pairs(fields) do
            if type(v) == "table" then ctx.eq(mine[key][3], v[3], what .. ": stays") else ctx.eq(mine[key], v, what .. ": stays") end
        end
    end
end)

ct.test("on screen: samples yield to real notices, follow no old group, and cover the categories of other addons", strict, function(ctx)
    local N = open(ctx); local lib, live = LibStub("LibThatThat-1.0"), {}
    lib.ObserveNotices("Live", function(event, r) if r.type == "sample" then ctx.eq(r.requested, "very_low", "urgency"); live[r.id] = event ~= "cancelled" and event ~= "expired" or nil end end)
    N.handle.SetDisplay("pets", {}); N.handle.SetCategory("pets", { display = "pets" }); N.Sample(); ctx.eq(samples(ctx).pets, "pets", "a group of another addon")
    layout(ctx, 2); ctx.advance(0.2); ctx.ok(next(live), "samples show"); N.Undo(); ctx.advance(0.2); ctx.eq(next(live), nil, "gone after undo")
    group(ctx, "combat", "Own group"); ctx.advance(0.2); ctx.ok(next(live), "a sample"); group(ctx, "combat", "With the others"); ctx.advance(0.2); ctx.eq(next(live), nil, "gone with its group")
end)

ct.test("on screen: in a narrow window the list and the switch go below the name", strict, function(ctx)
    open(ctx); local row = field(ctx, "world"); local wide = row.Refresh(560); local narrow = row.Refresh(300)
    ctx.ok(narrow > wide, "a second line"); ctx.ok(row.group.frame:GetWidth() + row.shown.frame:GetWidth() <= 300, "both fit"); ctx.ok(find(row.shown, "Show on screen"), "the check box says what it does")
end)

ct.test("on screen: the test plan hears which category moved, which layout came, and whether a sample shows", strict, function(ctx)
    local N, heard = open(ctx), {}; ctx.ns.Report = function(key, value) heard[key] = value end
    N.Place("quests", "*new"); ctx.eq(heard["screen.place"], "quests own", "which one"); N.Place("combat", "*new"); ctx.eq(heard["screen.place"], "combat own", "the plan's one")
    N.Arrange("center"); ctx.eq(heard["screen.layout"], "center", "not one group"); N.Arrange("one"); ctx.eq(heard["screen.layout"], "one", "one group")
    N.handle.SetAddon("MissedThat", { muted = true }); ctx.eq(N.Sample(), false, "a muted sample is no success")
end)

ct.test("on screen: says why no sample shows when MissedThat is muted in the library's window", strict, function(ctx)
    local N = open(ctx); N.Sample(); ctx.ok(not shown(ctx, "Samples and lines from chat are muted"), "not muted")
    N.handle.SetAddon("MissedThat", { muted = true }); ctx.advance(0.3); ctx.ok(shown(ctx, "Samples and lines from chat are muted"), "says why")
    local button; for _, row in ipairs(ctx.ns.Settings.window.form.rows) do for _, b in ipairs(row.buttons or {}) do if b.title:GetText() == "More choices for each addon" then button = b end end end
    ctx.ok(button and button:IsVisible(), "the button it names is there, also when no addon sends")
end)

ct.test("on screen: text, icons and the background color can change for one group", strict, function(ctx)
    local N = open(ctx)
    N.Set("look", nil, { textOpacity = 0.7, color = { 0.1, 0.2, 0.3 } }); ctx.eq(N.Get().iconOpacity, 0.7, "icons follow the text")
    group(ctx, "combat", "Own group"); N.Toggle("combat"); local id = N.Get().categories.combat.display
    ctx.eq(value(ctx, "combat.look", "Icon opacity"), "70", "follows"); enter(ctx, "combat.look", "Text opacity", "40"); N.Set("display", id, { color = { 1, 0, 0 } })
    ctx.eq(N.Get().displays[id].textOpacity, 0.4, "its own"); ctx.eq(N.Get().textOpacity, 0.7, "not the others"); ctx.eq(value(ctx, "combat.look", "Icon opacity"), "40", "icons follow their group")
    layout(ctx, 1); N.Undo(); ctx.eq(N.Get().displays[id].textOpacity, 0.4, "undo brings the text back"); ctx.eq(N.Get().displays[id].color[1], 1, "and the color")
end)

ct.test("on screen: the own look of an addon stays through a quick layout and its undo", strict, function(ctx)
    local N = open(ctx); join("SellThat", "money"); N.handle.SetAddon("SellThat", { detached = true, rows = 3, scale = 1.5, textOpacity = 0.5, color = { 0, 0, 1 } })
    layout(ctx, 2); layout(ctx, 1); N.Undo(); N.Set("addon", "SellThat", { muted = true })
    local mine = N.Get().sources.SellThat
    ctx.eq(mine.rows, 3, "rows"); ctx.eq(mine.scale, 1.5, "size"); ctx.eq(mine.textOpacity, 0.5, "text"); ctx.eq(mine.color[3], 1, "color")
end)

ct.test("on screen: an older copy of the library shows no controls that it does not have", strict, function(ctx)
    LibStub("LibThatThat-1.0").NewLookSettings = nil
    local N = open(ctx); N.Toggle("combat"); group(ctx, "combat", "Own group"); ctx.eq(field(ctx, "combat.look"), nil, "no look"); ctx.ok(field(ctx, "combat.maximum"), "the rest stays")
end)

ct.test("on screen: each group has its own number of notices, 3 until the player chooses", strict, function(ctx)
    local N = open(ctx); N.Set("look", nil, { rows = 7 })
    group(ctx, "combat", "Own group"); N.Toggle("combat"); local id = N.Get().categories.combat.display
    ctx.eq(value(ctx, "combat.look", "Show at once"), "3", "3, not the main number")
    enter(ctx, "combat.look", "Show at once", "5"); ctx.eq(N.Get().displays[id].rows, 5, "its own"); ctx.eq(N.Get().rows, 7, "the main number stays")
    layout(ctx, 1); N.Undo(); ctx.eq(N.Get().displays[id].rows, 5, "undo brings it back")
    press(ctx, "combat.look", "Default look"); ctx.eq(N.Get().displays[id].rows, nil, "reset"); ctx.eq(value(ctx, "combat.look", "Show at once"), "3", "3 again")
end)

ct.test("on screen: one addon gets its own group with its own look", strict, function(ctx)
    local N = open(ctx); join("SellThat", "money"); join("KeepThat", "loot"); ctx.advance(0.3); choose(ctx, "addon", "SellThat")
    local function mine() return N.Get().sources.SellThat end
    ctx.eq(field(ctx, "addon.look"), nil, "not yet"); field(ctx, "addon.own").control:Click(); ctx.advance(0.3); ctx.eq(mine().detached, true, "its own group")
    enter(ctx, "addon.look", "Size", "120"); enter(ctx, "addon.look", "Background opacity", "50"); enter(ctx, "addon.look", "Show at once", "2")
    ctx.eq(mine().scale, 1.2, "size"); ctx.eq(mine().opacity, 0.5, "background"); ctx.eq(mine().rows, 2, "number"); ctx.eq(N.Get().scale, 1, "only that addon")
    choose(ctx, "addon.maximum", "Low"); ctx.eq(mine().maximum, "low", "level")
    choose(ctx, "addon", "KeepThat"); ctx.eq(field(ctx, "addon.look"), nil, "the other one has none"); choose(ctx, "addon", "SellThat"); ctx.eq(value(ctx, "addon.look", "Size"), "120", "and this one keeps its look")
    press(ctx, "addon.look", "Default look"); ctx.eq(mine().scale, nil, "default"); ctx.eq(mine().maximum, "low", "the level stays"); ctx.eq(mine().detached, true, "still its own group")
    field(ctx, "addon.own").control:Click(); ctx.advance(0.3); ctx.ok(not mine().detached, "back with the others")
end)

ct.test("on screen: the group of one addon can be sampled, moved, locked and put back", strict, function(ctx)
    local N = open(ctx); join("SellThat", "money"); ctx.advance(0.3); field(ctx, "addon.own").control:Click(); ctx.advance(0.3)
    local function mine() return N.Get().sources.SellThat end
    local heard; local h = LibStub("LibThatThat-1.0").ObserveNotices("Test", function(event, r) if r.source == "SellThat" or r.sourceTitle == "SellThat" then heard = r.temporary end end)
    press(ctx, "addon.look", "Show sample"); ctx.eq(heard, true, "a temporary sample of that addon"); h.Release()
    local moved, reset, real, write = 0, 0, N.handle.MoveAddon, N.handle.SetAddon
    N.handle.MoveAddon = function(id) moved = moved + 1; ctx.eq(id, "SellThat", "that addon"); return real(id) end
    N.handle.SetAddon = function(id, fields) if fields.point == false then reset = reset + 1 end; return write(id, fields) end
    press(ctx, "addon.look", "Reset position"); ctx.eq(reset, 1, "a free place")
    ctx.ok(find(field(ctx, "addon.look"), "Lock position"), "offered"); ctx.eq(N.Set("addon", "SellThat", { locked = true }), true, "locked"); ctx.advance(0.3); ctx.eq(mine().locked, true, "said")
    press(ctx, "addon.look", "Move"); press(ctx, "addon.look", "Reset position"); ctx.eq(moved, 0, "locked: does not move"); ctx.eq(reset, 1, "nor go back"); ctx.eq(select(2, real("SellThat")), "locked", "why")
    N.Set("addon", "SellThat", { locked = false }); ctx.advance(0.3); press(ctx, "addon.look", "Move"); ctx.eq(moved, 1, "moves again")
end)

ct.test("on screen: the icon of MissedThat is known to the library, the same one as on its windows", strict, function(ctx)
    local N, O = open(ctx)
    ctx.ok(N.Source(), "joined")
    local icon = "Interface\\AddOns\\MissedThat\\Media\\icon.tga"
    ctx.eq(N.handle.Get().sources.MissedThat.icon, icon, "notices"); ctx.eq(ctx.ns.Minimap.button.icon:GetTexture(), icon, "minimap button")
end)

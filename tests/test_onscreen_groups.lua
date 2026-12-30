-- The page "On screen": groups of categories, their look, quick layouts and undo.
local ct = ...
local H = require("onscreen_helpers")
local open, field, group, groupOf, layout, find, value, enter, press, samples, join = H.open, H.field, H.group, H.groupOf, H.layout, H.find, H.value, H.enter, H.press, H.samples, H.join
local strict = { failOnError = true }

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
    local N, got = open(ctx), nil; N.Toggle("combat")
    -- One observer from before the group: a later one would hear the sample of the new group again.
    local h = LibStub("LibThatThat-1.0").ObserveNotices("Test", function(event, r) if event == "shown" and r.type == "sample" and r.category == "combat" then got = r.detail end end)
    group(ctx, "combat", "Own group"); local id = N.Get().categories.combat.display
    local function display() return N.Get().displays[id] end
    local x, y = display().x, display().y
    ctx.advance(0.1); ctx.eq(got, "Combat", "the new group shows one"); got = nil
    press(ctx, "combat.look", "Show sample"); ctx.advance(0.1); ctx.eq(got, "Combat", "a new sample after the click"); h.Release()
    N.Set("display", id, { point = "CENTER", x = 11, y = 12 }); press(ctx, "combat.look", "Reset position")
    ctx.ok(display().x ~= 11 and display().y ~= 12, "a free place again")
    N.Set("display", id, { locked = true }); x, y = display().x, display().y; ctx.advance(0.3)
    press(ctx, "combat.look", "Reset position"); ctx.eq(display().x, x, "locked: stays"); ctx.eq(display().y, y, "locked: stays")
    ctx.eq(select(2, N.Move(id)), "locked", "and does not move"); press(ctx, "combat.look", "Default look"); ctx.eq(display().locked, true, "the look does not unlock it")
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

ct.test("on screen: moving a group, but not in a fight", strict, function(ctx)
    local N = open(ctx); group(ctx, "combat", "Own group")
    ctx.eq(N.Move(N.Get().categories.combat.display), true, "a sample to drag"); N.Reset()
    local real = InCombatLockdown; InCombatLockdown = function() return true end
    ctx.eq(select(2, N.Move()), "combat", "not in a fight"); InCombatLockdown = real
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

ct.test("on screen: text, icons and the background color can change for one group", strict, function(ctx)
    local N = open(ctx)
    N.Set("look", nil, { textOpacity = 0.7, color = { 0.1, 0.2, 0.3 } }); ctx.eq(N.Get().iconOpacity, 0.7, "icons follow the text")
    group(ctx, "combat", "Own group"); N.Toggle("combat"); local id = N.Get().categories.combat.display
    ctx.eq(value(ctx, "combat.look", "Icon opacity"), "70", "follows"); enter(ctx, "combat.look", "Text opacity", "40"); N.Set("display", id, { color = { 1, 0, 0 } })
    ctx.eq(N.Get().displays[id].textOpacity, 0.4, "its own"); ctx.eq(N.Get().textOpacity, 0.7, "not the others"); ctx.eq(value(ctx, "combat.look", "Icon opacity"), "40", "icons follow their group")
    layout(ctx, 1); N.Undo(); ctx.eq(N.Get().displays[id].textOpacity, 0.4, "undo brings the text back"); ctx.eq(N.Get().displays[id].color[1], 1, "and the color")
end)

ct.test("on screen: each group has its own number of notices, 3 until the player chooses", strict, function(ctx)
    local N = open(ctx); N.Set("look", nil, { rows = 7 })
    group(ctx, "combat", "Own group"); N.Toggle("combat"); local id = N.Get().categories.combat.display
    ctx.eq(value(ctx, "combat.look", "Show at once"), "3", "3, not the main number")
    enter(ctx, "combat.look", "Show at once", "5"); ctx.eq(N.Get().displays[id].rows, 5, "its own"); ctx.eq(N.Get().rows, 7, "the main number stays")
    layout(ctx, 1); N.Undo(); ctx.eq(N.Get().displays[id].rows, 5, "undo brings it back")
    press(ctx, "combat.look", "Default look"); ctx.eq(N.Get().displays[id].rows, nil, "reset"); ctx.eq(value(ctx, "combat.look", "Show at once"), "3", "3 again")
end)

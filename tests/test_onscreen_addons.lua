-- The page "On screen": the choices for one addon.
local ct = ...
local H = require("onscreen_helpers")
local open, field, choose, layout, find, value, enter, press, shown, join = H.open, H.field, H.choose, H.layout, H.find, H.value, H.enter, H.press, H.shown, H.join
local strict = { failOnError = true }

ct.test("on screen: another category for one addon, and its mute", strict, function(ctx)
    local N = open(ctx); ctx.eq(field(ctx, "addon"), nil, "no addon yet"); join("SellThat", "money"); join("KeepThat", "loot"); ctx.ns.Settings.window.Refresh()
    ctx.ok(not shown(ctx, "None of your addons"), "somebody sends"); choose(ctx, "addon", "SellThat"); choose(ctx, "addon.category", "Loot")
    ctx.eq(N.Get().sources.SellThat.category, "loot", "moved"); ctx.eq(N.Get().sources.KeepThat.category, nil, "only that one")
    field(ctx, "addon.shown").control:Click(); ctx.eq(N.Get().sources.SellThat.muted, true, "muted"); ctx.eq(N.Get().sources.SellThat.category, "loot", "the category stays")
    choose(ctx, "addon.category", "Sales and money (chosen by the addon)"); ctx.eq(N.Get().sources.SellThat.category, nil, "back")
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

ct.test("on screen: the own look of an addon stays through a quick layout and its undo", strict, function(ctx)
    local N = open(ctx); join("SellThat", "money"); N.handle.SetAddon("SellThat", { detached = true, rows = 3, scale = 1.5, textOpacity = 0.5, color = { 0, 0, 1 } })
    layout(ctx, 2); layout(ctx, 1); N.Undo(); N.Set("addon", "SellThat", { muted = true })
    local mine = N.Get().sources.SellThat
    ctx.eq(mine.rows, 3, "rows"); ctx.eq(mine.scale, 1.5, "size"); ctx.eq(mine.textOpacity, 0.5, "text"); ctx.eq(mine.color[3], 1, "color")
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

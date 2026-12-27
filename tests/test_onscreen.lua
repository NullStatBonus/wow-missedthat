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
-- What the player picks in a list or types next to a slider.
local function choose(ctx, key, title)
    field(ctx, key).control:Click(); ctx.advance(0.1)
    for _, b in ipairs(field(ctx, key).menu.buttons or field(ctx, key).menu.rows or {}) do
        if b:IsShown() and b.title:GetText() == title then b:Click(); ctx.advance(0.3); return end
    end
    error("no choice " .. title)
end
local function shown(ctx, words)
    for _, row in ipairs(ctx.ns.Settings.window.form.rows) do
        local text = row.frame:IsShown() and row.frame.GetText and row.frame:GetText()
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
    choose(ctx, "grow", "Down"); ctx.eq(N.Get().grow, "down", "by click")
end)

ct.test("on screen: a category gets its own place, shares one, and goes back", strict, function(ctx)
    local N = open(ctx); join("KeepThat", "loot")
    ctx.eq(N.State("combat"), "With all others", "at first"); ctx.eq(field(ctx, "combat.where"), nil, "closed")
    N.Toggle("combat"); ctx.ok(field(ctx, "combat.where"), "open")
    choose(ctx, "combat.where", "Own place")
    local all = N.Get(); local id = all.categories.combat.display
    ctx.ok(all.displays[id].point, "a free place"); ctx.eq(N.State("combat"), "Own place", "said")
    N.Toggle("loot"); choose(ctx, "loot.where", "With Combat")
    ctx.eq(N.Get().categories.loot.display, id, "shared"); ctx.eq(N.State("loot"), "With Combat", "said")
    choose(ctx, "loot.where", "Own place"); ctx.ok(N.Get().categories.loot.display ~= id, "apart again")
    choose(ctx, "loot.where", "With all others"); choose(ctx, "combat.where", "With all others")
    ctx.eq(next(N.Get().displays), nil, "no empty place stays")
end)

ct.test("on screen: a place has its own look, or follows all notices", strict, function(ctx)
    local N = open(ctx); N.Toggle("combat"); choose(ctx, "combat.where", "Own place")
    local function display() local all = N.Get(); return all.displays[all.categories.combat.display] end
    local x = display().x
    ctx.eq(field(ctx, "combat.scale"), nil, "no size of its own"); choose(ctx, "combat.look", "Its own")
    ctx.eq(display().scale, 1, "starts like the others"); ctx.ok(field(ctx, "combat.scale"), "size")
    N.Set("look", nil, { opacity = 0.5 }); N.Set("display", N.Get().categories.combat.display, { opacity = false })
    ctx.eq(field(ctx, "combat.opacity").inputs.value and field(ctx, "combat.opacity").inputs.value:GetText() or select(2, next(field(ctx, "combat.opacity").inputs)):GetText(), "50", "what it follows, when only the size is its own")
    choose(ctx, "combat.look", "Like all notices"); ctx.eq(display().scale, nil, "follows again"); ctx.eq(display().x, x, "same place")
end)

ct.test("on screen: mute and highest urgency", strict, function(ctx)
    local N = open(ctx); local src = join("SellThat", "money")
    N.Toggle("money"); choose(ctx, "money.maximum", "Low"); ctx.eq(N.Get().categories.money.maximum, "low", "limit"); ctx.eq(N.State("money"), "At most: Low", "said")
    field(ctx, "money.shown").control:Click(); ctx.eq(N.Get().categories.money.muted, true, "muted"); ctx.eq(N.Get().categories.money.maximum, "low", "the limit stays")
    ctx.eq(select(2, src.Send({ type = "sold", title = "3 sold" })), "muted", "not shown"); ctx.eq(field(ctx, "money.maximum"), nil, "nothing else to choose"); ctx.eq(N.State("money"), "Muted", "said")
    field(ctx, "money.shown").control:Click(); ctx.ok(not N.Get().categories.money.muted, "shown again")
    choose(ctx, "money.maximum", "As sent"); ctx.eq(N.Get().categories.money.maximum, nil, "no limit")
end)

ct.test("on screen: another category for one addon, and its mute", strict, function(ctx)
    local N = open(ctx); ctx.eq(field(ctx, "addon"), nil, "no addon yet"); join("SellThat", "money"); join("KeepThat", "loot"); ctx.ns.Settings.window.Refresh()
    ctx.ok(not shown(ctx, "None of your addons"), "somebody sends"); choose(ctx, "addon", "SellThat"); choose(ctx, "addon.category", "Loot")
    ctx.eq(N.Get().sources.SellThat.category, "loot", "moved"); ctx.eq(N.Get().sources.KeepThat.category, nil, "only that one")
    field(ctx, "addon.shown").control:Click(); ctx.eq(N.Get().sources.SellThat.muted, true, "muted"); ctx.eq(N.Get().sources.SellThat.category, "loot", "the category stays")
    choose(ctx, "addon.category", "As sent (Sales and money)"); ctx.eq(N.Get().sources.SellThat.category, nil, "back")
end)

ct.test("on screen: everything back in one place, and moving", strict, function(ctx)
    local N = open(ctx); N.Toggle("combat"); choose(ctx, "combat.where", "Own place"); N.Set("category", "combat", { maximum = "high" })
    ctx.eq(N.Move(N.Get().categories.combat.display), true, "a sample to drag"); N.Reset()
    ctx.eq(next(N.Get().displays), nil, "one place"); ctx.eq(N.Get().categories.combat.maximum, "high", "limits stay")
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
    N.Toggle("combat"); choose(ctx, "combat.where", "With pets"); choose(ctx, "combat.where", "With all others")
    ctx.ok(N.Get().displays.pets, "the place of another category stays")
    ctx.eq(field(ctx, "addon.category").control.title:GetText(), "crafting", "its name is shown")
    MissedThatDB.notices.shared.categories.combat = { maximum = "critical" }; MissedThatDB.notices.shared.revision = 1e6; MissedThatDB.notices.shared.changed = 9e9
    N.handle.Release(); N.handle = nil; N.Join(); ctx.ns.Settings.window.Refresh()
    ctx.eq(N.State("combat"), "With all others", "an unknown level counts as none")
    ctx.eq(N.Set("category", "combat", { muted = true }), true, "still possible"); ctx.eq(MissedThatDB.notices.shared.categories.combat.maximum, "critical", "and it stays saved")
end)

ct.test("on screen: nothing can be changed while MissedThat's own settings are from a newer version", { failOnError = true, savedVariables = { MissedThatDB = { version = 9 } } }, function(ctx)
    local N = open(ctx)
    ctx.ok(shown(ctx, "A newer version saved these settings"), "says why"); ctx.eq(N.Set("look", nil, { rows = 5 }), false, "refused")
    N.Toggle("combat"); ctx.ok(field(ctx, "combat.where"), "still readable"); ctx.eq(N.Place("combat", "*new"), false, "no new place"); ctx.eq(next(N.Get().displays), nil, "none made")
end)

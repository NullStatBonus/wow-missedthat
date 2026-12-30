-- The page "Appearance", and the looks that players bring from older builds.
-- Split from test_settings.lua, so that no file needs more than CheckThat's 300 seconds.
local ct = ...
local strict = { failOnError = true }

-- The tabs of a page, in order: [n] = { id, title }.
local function tabs(ctx)
    local out = {}
    for _, b in ipairs(ctx.ns.Settings.window.tabs and ctx.ns.Settings.window.tabs.buttons or {}) do if b:IsShown() then out[#out + 1] = b end end
    return out
end
local function names(ctx)
    local out = {}
    for _, b in ipairs(tabs(ctx)) do out[#out + 1] = b.title:GetText() end
    return table.concat(out, ", ")
end
-- What a player has from an older build.
local function before(theme)
    return { failOnError = true, savedVariables = { MissedThatDB = { version = 1, theme = theme, notices = { version = 1, shared = { version = 1, changed = 5, revision = 5, writer = "MissedThat",
        rows = 4, scale = 0.6, opacity = 0.6, point = "TOP", x = 30, y = -200, rules = { changed = 5, revision = 5, writer = "MissedThat" } } } } } }
end
local function same(ctx, theme, when)
    local O, all = ctx.ns.Settings, ctx.ns.OnScreen
    O.Open("appearance"); ctx.advance(0.5)
    ctx.eq(O.themes.Selected(), theme or "black", when .. ": the theme"); ctx.eq(O.themes.Joined(), false, when .. ": its own"); ctx.eq(ctx.ns.Store.account.theme, theme or "black", when .. ": saved")
    local style = O.themes.Style()
    if not theme then ctx.eq(table.concat(style["surface.panel.fill"], ","), "0,0,0", when .. ": black") end
    for _, key in ipairs({ "opacity", "textOpacity", "iconOpacity", "scale" }) do ctx.eq((style.look or {})[key], nil, when .. ": no change to windows, " .. key) end
    all.Join(); local got = all.Get()
    ctx.eq(got.scale, 0.6, when .. ": the size of notices"); ctx.eq(got.opacity, 0.6, when .. ": their background"); ctx.eq(got.rows, 4, when .. ": their number"); ctx.eq(got.x, 30, when .. ": their place")
    ctx.eq(ctx.ns.Store.account.sharedTheme, nil, when .. ": no shared theme")
end

ct.test("settings: Appearance has the tabs Theme and Notices, in this order", strict, function(ctx)
    local O = ctx.ns.Settings
    O.Open("appearance"); ctx.advance(0.3); ctx.eq(names(ctx), "Theme, Notices", "tabs")
    tabs(ctx)[2]:Click(); ctx.advance(0.3); ctx.ok(O.window.form, "the second one opens")
    local found; for _, r in ipairs(O.window.form.rows) do for _, b in ipairs(r.buttons or {}) do if b.title:GetText() == "Groups and layouts" then found = b end end end
    found:Click(); ctx.advance(0.3); ctx.eq(O.window.id, "screen", "and leads to the page with the groups")
end)

for _, theme in ipairs({ "black", "frostguard" }) do
    local saved = theme ~= "black" and theme or nil
    ct.test("settings: a player who comes from an older build sees the same look, " .. theme, before(saved), function(ctx)
        same(ctx, saved, "after the update"); ctx.reload(); same(ctx, saved, "after a reload"); ctx.reload({ character = { name = "Alt" } }); same(ctx, saved, "on another character")
    end)
end

ct.test("settings: a look that was reset stays reset", strict, function(ctx)
    local O = ctx.ns.Settings
    O.Open("appearance"); O.themes.SetLook({ opacity = 0.5, scale = 0.8 }); ctx.advance(1); ctx.reload(); O = ctx.ns.Settings
    O.Open("appearance"); ctx.eq(O.themes.Look().opacity, 0.5, "kept"); O.themes.SetLook({ opacity = false, scale = false }); ctx.advance(1); ctx.reload(); O = ctx.ns.Settings
    O.Open("appearance"); ctx.eq(O.themes.Look().opacity, nil, "gone"); ctx.eq(O.themes.Look().scale, nil, "size too"); ctx.eq(O.themes.Selected(), "classic", "the theme stays")
end)

ct.test("settings: Classic without a look of its own follows the shared theme, until the player goes back", strict, function(ctx)
    local lib = LibStub("LibThatThat-1.0")
    local function other(id) local db = { look = {} }; return assert(lib.NewThemes({ id = id, addon = id, saved = db, look = function() return db.look end, get = function() return db.theme end, set = function(v) db.theme = v; return true end })) end
    local first = other("AAA"); local O = ctx.ns.Settings; O.Open("appearance"); ctx.advance(0.3); local last = other("ZZZ")
    first.Join(true); last.Join(true); first.SelectShared("frostguard"); first.SetLook({ opacity = 0.4 }, true); ctx.advance(1)
    ctx.eq(last.Selected(), "frostguard", "the others share"); ctx.eq(O.themes.Selected(), "frostguard", "and MissedThat follows"); ctx.eq(O.themes.Look().opacity, 0.4, "with its look")
    O.themes.Join(false); ctx.advance(1); ctx.eq(O.themes.Selected(), "classic", "and back"); ctx.eq(ctx.ns.Store.account.theme, "classic", "never saved over")
end)

ct.test("settings: an older copy of the library still shows the theme list", strict, function(ctx)
    local O, lib = ctx.ns.Settings, LibStub("LibThatThat-1.0")
    local make = lib.NewThemes
    lib.NewThemes = function(o) local v, why = make(o); if v then v.SettingsTab, v.NewSettings = nil, nil end; return v, why end
    O.themes = nil; O.Open("appearance"); ctx.advance(0.3); ctx.eq(names(ctx), "", "no tabs"); ctx.ok(O.window.form.rows[2].control, "the list"); O.themes.Select("frostguard"); ctx.advance(1); ctx.eq(ctx.ns.Store.account.theme, "frostguard", "saved")
end)

ct.test("settings: no Notices tab while the notice settings cannot be changed", { failOnError = true, savedVariables = { MissedThatDB = { version = 9 } } }, function(ctx)
    ctx.ns.Settings.Open("appearance"); ctx.advance(0.3); ctx.eq(names(ctx), "Theme", "only the theme")
end)

ct.test("settings: the newest shared theme in our saved data reaches other addons without opening a window", { failOnError = true, savedVariables = { MissedThatDB = { version = 1,
    sharedTheme = { version = 1, theme = "frostguard", changed = 9, revision = 2, writer = "MissedThat" } } } }, function(ctx)
    local db = { look = { shared = true }, sharedTheme = { version = 1, theme = "wildgrove", changed = 5, revision = 1, writer = "AAA" } }
    local v = assert(LibStub("LibThatThat-1.0").NewThemes({ id = "AAA", addon = "AAA", saved = db, look = function() return db.look end, get = function() end, set = function() return true end }))
    ctx.advance(1); ctx.eq(v.Selected(), "frostguard", "the newest one")
end)

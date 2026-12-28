-- Pictures, text and the narrow layout of the history window, and the minimap button.
local ct = ...
local H = require("window_helpers")
local start, note, shown, click, pick, strict = H.start, H.note, H.shown, H.click, H.pick, H.strict

ct.test("window: a narrow window has the drawers in a menu", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("A", "one")); S.Add(note("A", "help", { type = "reply" })); W.Show()
    local p = W.Parts()
    ctx.ok(p.rail.frame:IsShown() and not p.tools.place.frame:IsShown(), "wide")
    W.view.frame:SetSize(420, 460); W.Refresh(); ctx.advance(0.1)
    ctx.ok(not p.rail.frame:IsShown() and p.tools.place.frame:IsShown(), "narrow")
    pick(ctx, p.tools.place, "Replies"); ctx.eq(shown(ctx), "help", "picked")
end)

ct.test("minimap: the number of new notices, clicks, and turning it off", strict, function(ctx)
    local S, W = start(ctx)
    local M = ctx.ns.Minimap
    S.Add(note("DBM", "one")); S.Add(note("DBM", "two")); ctx.advance(0.6)
    ctx.eq(tostring(M.button.count:GetText()), "2", "count")
    ctx.eq(M.button.icon:GetTexture(), "Interface\\AddOns\\MissedThat\\Media\\icon.tga", "our own icon")
    M.button:Click("LeftButton"); ctx.ok(W.IsShown(), "opens"); M.button:Click("LeftButton"); ctx.ok(not W.IsShown(), "closes")
    ctx.eq(M.button.count:GetText() or "", "", "read")
    M.button:Click("RightButton"); ctx.eq(ctx.ns.Settings.window.id, "home", "settings")
    S.account.noMinimap = true; M.Refresh(); ctx.ok(not M.button:IsShown(), "off")
    SlashCmdList.MISSEDTHAT(""); ctx.ok(W.IsShown(), "the command works too")
    ctx.eq(SLASH_MISSEDTHAT1, "/missedthat", "full command"); ctx.eq(SLASH_MISSEDTHAT2, "/mst", "short command")
end)

ct.test("window: the text and pictures in the history follow the player's opacity", { failOnError = true }, function(ctx)
    local W, O = ctx.ns.Window, ctx.ns.Settings
    ctx.ns.Store.Add({ addon = "DBM", method = "chat", title = "one", image = 134400, urgency = "high", category = "world" })
    W.Show(); ctx.advance(0.3)
    -- The game keeps opacity in steps of 1/255.
    local function near(got, want, what) ctx.ok(math.abs(got - want) < 0.005, what .. " " .. got) end
    local function first() return W.Parts().list.buttons[1].missedThat end
    near(first().title:GetAlpha(), 1, "solid at first"); near(first().pic:GetAlpha(), 1, "the picture too")
    O.Open("appearance"); O.themes.SetLook({ textOpacity = 0.5, iconOpacity = 0.25 }); ctx.advance(1)
    near(first().title:GetAlpha(), 0.5, "text"); near(first().at:GetAlpha(), 0.5, "the time"); near(first().pic:GetAlpha(), 0.25, "picture"); near(W.Parts().text.sum:GetAlpha(), 0.5, "the summary")
    ctx.reload(); W, O = ctx.ns.Window, ctx.ns.Settings
    W.Show(); ctx.advance(0.3); near(first().title:GetAlpha(), 0.5, "after a reload")
    O.Open("appearance"); O.themes.SetLook({ textOpacity = false, iconOpacity = false }); ctx.advance(1); near(first().title:GetAlpha(), 1, "solid again"); near(first().pic:GetAlpha(), 1, "the picture as well")
end)

-- The visible buttons with a shared glyph, by the name of the glyph. Also whether a button still types a sign.
local function glyphs(root)
    local found, typed = {}, nil
    local function walk(f)
        if f:IsObjectType("Button") then
            if type(f.glyph) == "table" then found[f.glyph.name] = f end
            for _, r in ipairs({ f:GetRegions() }) do if r:GetObjectType() == "FontString" and r:IsVisible() and r:GetText() == "×" then typed = true end end
        end
        for _, c in ipairs({ f:GetChildren() }) do if c:IsVisible() then walk(c) end end
    end
    walk(root)
    return found, typed
end

ct.test("window: glyphs of the library in the title bar, the search and the groups", strict, function(ctx)
    local S, W = start(ctx); local O = ctx.ns.Settings
    S.Add(note("DBM", "one")); W.Show(); W.Parts().tools.search.inputs.value:SetText("one"); ctx.advance(0.6)
    local found, typed = glyphs(W.view.frame)
    ctx.ok(found.close, "close"); ctx.ok(found.settings, "gear"); ctx.eq(W.gear, nil, "no gear of our own"); ctx.ok(not typed, "nothing typed")
    W.Parts().tools.search.Clear(); W.Parts().tools.by.buttons[2]:Click(); shown(ctx)
    local function fold() for _, b in ipairs(W.Parts().list.buttons) do if b:IsShown() and b.boundRow and b.boundRow.kind == "group" then ctx.ok(b.fold.frame:IsShown(), "drawn"); return b.fold.name end end end
    ctx.eq(fold(), "chevron-down", "open group"); click(ctx, "DBM (1"); shown(ctx); ctx.eq(fold(), "chevron-right", "closed group")
    found.settings:Click(); ctx.advance(0.3); ctx.ok(O.window.frame:IsShown(), "the gear opens the settings")
    found, typed = glyphs(O.window.frame); ctx.ok(found.close, "close of the settings"); ctx.ok(not typed, "nothing typed there")
    found.close:Click(); ctx.advance(0.1); ctx.ok(not O.window.frame:IsShown(), "closes")
end)

ct.test("window: an older copy of the library without glyphs still has a gear, groups and settings", strict, function(ctx)
    local S, W = start(ctx); local O, lib = ctx.ns.Settings, LibStub("LibThatThat-1.0")
    -- An older copy does not know controls, and refuses the new close style.
    for _, name in ipairs({ "NewWindow", "NewSettingsWindow" }) do
        local real = lib[name]
        lib[name] = function(h)
            if h.closeStyle == "glyph" then return nil, "closeStyle" end
            return real(setmetatable({}, { __index = function(_, key) if key ~= "controls" then return h[key] end end }))
        end
    end
    lib.NewGlyph, lib.NewTitleControls, lib.NewGlyphButton = nil, nil, nil
    S.Add(note("DBM", "one")); W.Show(); W.Parts().tools.by.buttons[2]:Click()
    ctx.eq(shown(ctx), "DBM (1, 1 new) / one", "groups"); click(ctx, "DBM (1"); ctx.eq(shown(ctx), "DBM (1, 1 new)", "closed")
    W.gear.buttons[1]:Click(); ctx.advance(0.3); ctx.ok(O.window.frame:IsShown(), "settings")
end)

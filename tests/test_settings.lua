local ct = ...
local strict = { failOnError = true }

local function row(ctx, n) return ctx.ns.Settings.window.form.rows[n] end

ct.test("settings: the pages and their order match the sibling addons", strict, function(ctx)
    local O = ctx.ns.Settings
    for _, page in ipairs({ "home", "sources", "screen", "appearance", "advanced", "about" }) do
        O.Open(page); ctx.advance(0.1); ctx.eq(O.window.id, page, page)
    end
    O.Open("nonsense"); ctx.eq(O.window.id, "home", "an unknown page")
    SlashCmdList.MISSEDTHAT("settings Sources"); ctx.eq(O.window.id, "sources", "by command")
end)

ct.test("settings: switches change what is recorded and shown", strict, function(ctx)
    local S, O = ctx.ns.Store, ctx.ns.Settings
    LibStub("LibThatThat-1.0").ObserveNotices = nil -- an older library
    O.Open("sources"); ctx.advance(0.1)
    row(ctx, 2).control:Click(); ctx.eq(S.off.chat, true, "chat is off")
    row(ctx, 2).control:Click(); ctx.eq(S.off.chat, nil, "and on")
    local function rows() local n = 0; for _, r in ipairs(O.window.form.rows) do if r.frame:IsShown() then n = n + 1 end end; return n end
    ctx.eq(rows(), 9, "not offered without shared notices")
    LibStub("LibThatThat-1.0").ObserveNotices = function() end; O.Open("home"); O.Open("sources"); ctx.advance(0.1)
    ctx.eq(rows(), 10, "offered once a newer library brings them")
    O.Open("home"); ctx.advance(0.1)
    row(ctx, 5).control:Click(); ctx.eq(S.account.noFold, true, "no folding")
    row(ctx, 7).control:Click(); ctx.eq(ctx.ns.Minimap.button:IsShown(), false, "no button")
end)

ct.test("settings: the history is deleted only after a question", strict, function(ctx)
    local S, O = ctx.ns.Store, ctx.ns.Settings
    S.Clear(); S.Add({ addon = "DBM", method = "chat", title = "one" })
    O.Open("advanced"); ctx.advance(0.1); O.AskClear(); ctx.advance(0.1)
    ctx.eq(#(S.View()), 1, "still there"); O.ask.confirm:Click(); ctx.advance(0.1); ctx.eq(#(S.View()), 0, "deleted")
end)

ct.test("settings: a theme is saved, and black is the default", strict, function(ctx)
    local O = ctx.ns.Settings
    ctx.ns.Window.Show(); O.Open("appearance"); ctx.eq(O.themes.Selected(), "black", "default")
    O.themes.Select("frostguard"); ctx.advance(1); ctx.eq(ctx.ns.Store.account.theme, "frostguard", "saved"); ctx.ok(ctx.ns.Window.IsShown(), "the history stays open")
end)

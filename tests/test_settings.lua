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
    ctx.eq(rows(), 15, "not offered without shared notices")
    LibStub("LibThatThat-1.0").ObserveNotices = function() end; O.Open("home"); O.Open("sources"); ctx.advance(0.1)
    ctx.eq(rows(), 16, "offered once a newer library brings them")
    O.Open("home"); ctx.advance(0.1)
    row(ctx, 5).control:Click(); ctx.eq(ctx.ns.Minimap.button:IsShown(), false, "no button")
end)

ct.test("settings: the history is deleted only after a question", strict, function(ctx)
    local S, O = ctx.ns.Store, ctx.ns.Settings
    S.Clear(); S.Add({ addon = "DBM", method = "chat", title = "one" })
    O.Open("advanced"); ctx.advance(0.1); O.AskClear(); ctx.advance(0.1)
    ctx.eq(#(S.View()), 1, "still there"); O.ask.confirm:Click(); ctx.advance(0.1); ctx.eq(#(S.View()), 0, "deleted")
end)

ct.test("settings: a theme is saved, and a new player starts with Classic", strict, function(ctx)
    local O = ctx.ns.Settings
    ctx.ns.Window.Show(); O.Open("appearance"); ctx.eq(O.themes.Selected(), "classic", "at first"); ctx.eq(O.Look(), nil, "nothing changed: 100% for the size and each opacity")
    ctx.reload(); O = ctx.ns.Settings; O.Open("appearance"); ctx.eq(O.themes.Selected(), "classic", "also after a reload"); ctx.ns.Window.Show()
    O.themes.Select("frostguard"); ctx.advance(1); ctx.eq(ctx.ns.Store.account.theme, "frostguard", "saved"); ctx.ok(ctx.ns.Window.IsShown(), "the history stays open")
end)

ct.test("settings: pages and headings follow the settings standard", strict, function(ctx)
    local O, lib, seen, order = ctx.ns.Settings, LibStub("LibThatThat-1.0"), {}, {}
    local make = lib.NewSettingsWindow
    lib.NewSettingsWindow = function(host)
        ctx.eq(host.width, nil, "the size of the library"); ctx.eq(host.formLayout.maxWidth, 600, "width of the rows")
        for _, page in ipairs(host.pages) do
            order[#order + 1] = page.id; seen[page.id] = page.group
            ctx.ok(page.help and #page.help <= 100 and select(2, page.help:gsub("%.", "")) == 1, page.id .. ": one short sentence")
        end
        return make(host)
    end
    O.Open("home"); ctx.eq(table.concat(order, " "), "home sources screen appearance advanced about", "order")
    ctx.eq(seen.screen, "Setup", "On screen is a feature page"); ctx.eq(seen.appearance, "Display", "Appearance"); ctx.eq(seen.advanced, "Addon", "Advanced")
end)

ct.test("settings: the summary in About is as wide as the rows of every page", strict, function(ctx)
    local O, lib, seen = ctx.ns.Settings, LibStub("LibThatThat-1.0"), {}
    local make = lib.NewAbout
    lib.NewAbout = function(body, width, ...)
        seen[#seen + 1] = width
        local about = assert(make(body, width, ...)); local refresh = about.Refresh
        about.Refresh = function(w) seen[#seen + 1] = w; return refresh(w) end
        return about
    end
    O.Open("about"); ctx.advance(0.1); ctx.ok(#seen >= 2, "drawn")
    for _, width in ipairs(seen) do ctx.eq(width, 600, "width") end
end)

ct.test("settings: a help text is one sentence, and what shows on the screen is called a notice", strict, function(ctx)
    local O, S, lib = ctx.ns.Settings, ctx.ns.Store, LibStub("LibThatThat-1.0")
    local make = lib.NewFormPage
    lib.NewFormPage = function(host)
        for _, item in ipairs(host.items) do ctx.ok(not (item.help or ""):find("[.!?]%s"), host.id .. ": " .. tostring(item.help)) end
        return make(host)
    end
    -- LibToast is the name of a library.
    local function read(f, where)
        for _, r in ipairs({ f:GetRegions() }) do
            local text = r:GetObjectType() == "FontString" and r:IsVisible() and r:GetText()
            if text then ctx.ok(not tostring(text):gsub("LibToast", ""):lower():find("toast"), where .. ": " .. text) end
        end
        for _, c in ipairs({ f:GetChildren() }) do if c:IsVisible() then read(c, where) end end
    end
    for _, page in ipairs({ "home", "sources", "screen", "advanced", "about" }) do O.Open(page); ctx.advance(0.3); read(O.window.frame, page) end
    ctx.ns.OnScreen.OpenNotices(); ctx.advance(0.3); read(O.window.frame, "notices"); O.window.frame:Hide()
    require("capture_helpers").senders(); ctx.advance(1); ctx.ns.Interest.login = nil; S.Clear(); ProbeSender.chat("one"); ctx.advance(1); local W = ctx.ns.Window
    W.Show(); ctx.advance(0.6)
    local b = W.Parts().list.buttons[1]; ctx.ok(b.toast.frame:IsShown(), "the button is offered"); b.toast.buttons[1]:Click(); ctx.advance(0.6); read(W.view.frame, "history")
    b:Click(); ctx.advance(0.3); ctx.ok(W.Parts().rule.toast.frame:IsVisible(), "the rule is offered"); read(W.Parts().drawer.frame, "details")
end)

-- What a typed command prints.
local function typed(ctx, text)
    local said, real = {}, print
    print = function(...) said[#said + 1] = table.concat({ ... }, " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
    local ok, err = pcall(SlashCmdList.MISSEDTHAT, text); print = real; assert(ok, err); ctx.advance(0.1)
    return said
end

ct.test("commands: help lists the rows of the CLI tab, and unknown words and pages get an answer", strict, function(ctx)
    local O, W = ctx.ns.Settings, ctx.ns.Window
    local help = typed(ctx, "Help")
    ctx.eq(table.concat(help, "\n"), "[MissedThat] /mst  Open or close the history.\n[MissedThat] /mst missed  Open or close what you missed.\n[MissedThat] /mst settings <page>  Open a settings page.\n[MissedThat] /mst check <addon>  For addon authors: see what MissedThat received from an addon.\n[MissedThat] /mst help  List the commands.", "help")
    ctx.eq(#O.COMMANDS, #help, "the same rows")
    ctx.eq(table.concat(typed(ctx, "nosuchcommand"), "\n"), "[MissedThat] Unknown command. Type /mst help.", "unknown command"); ctx.eq(W.IsShown(), false, "opens nothing")
    ctx.eq(table.concat(typed(ctx, "settings nosuchpage"), "\n"), "[MissedThat] Unknown page. Pages: home, sources, screen, appearance, advanced, about", "unknown page")
    ctx.ok(not O.window.frame:IsShown(), "no page opens")
    ctx.eq(#typed(ctx, "settings"), 0, "no answer"); ctx.eq(O.window.id, "home", "Home"); ctx.ok(O.window.frame:IsShown(), "open")
    ctx.eq(#typed(ctx, "settings About"), 0, "no answer"); ctx.eq(O.window.id, "about", "a page")
    typed(ctx, " "); ctx.eq(W.IsShown(), true, "no word opens the history")
end)

ct.test("commands: our own answers do not come into the history, and other lines still do", strict, function(ctx)
    require("capture_helpers").senders(); ctx.advance(1); local S = ctx.ns.Store; S.Clear()
    SlashCmdList.MISSEDTHAT("help"); SlashCmdList.MISSEDTHAT("nosuchcommand"); ProbeSender.chat("one"); ctx.advance(1)
    local rows = S.View({ hidden = true }); ctx.eq(#rows, 1, "one line"); ctx.eq(rows[1].entry.title, "one", "of the other addon")
end)

ct.test("settings: a sentence about the current state adds no space of its own", strict, function(ctx)
    local row = ctx.ns.Settings.Live(function() return "one line" end).create(UIParent)
    ctx.eq(row.Refresh(300), row.frame:GetRegions():GetStringHeight(), "as high as its text")
end)

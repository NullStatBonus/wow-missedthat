-- Draws each screen for a visual check. Run by hand: make screens
local ct = ...
ct.test("screens", {}, function(ctx)
    local ns = ctx.ns
    local S, W = ns.Store, ns.Window
    local clock = 1000000000
    S.now = function() return clock end
    ns.Interest.login = nil
    S.Load(); S.Clear()
    local function add(ago, addon, method, title, detail, more)
        clock = 1000000000 - ago * 60
        local n = { addon = addon, method = method, title = title, detail = detail }
        for k, v in pairs(more or {}) do n[k] = v end
        assert(S.Add(n))
    end
    ctx.capture("empty-before")
    W.Show(); ctx.advance(0.3); ctx.capture("empty"); W.view.Close()
    add(1530, "Auctionator", "chat", "Prices older than 7 days were removed", nil, { type = "status", urgency = "low" })
    for _, ago in ipairs({ 388, 210, 96 }) do add(ago, "Auctionator", "chat", "Scan complete", "12,480 auctions checked.", { category = "money" }) end
    add(95, "DBM", "chat", "DBM commands: /dbm lock, /dbm unlock", nil, { type = "reply" })
    clock = 1000000000 - 45 * 60; S.Look()
    add(38, "KeepThat", "chat", "You are about to delete a kept item", "Truefaith Vestments", { urgency = "emergency" })
    add(33, nil, "chat", "Your reagents are running low", "Fewer than 5 Symbols of Kings left.")
    add(26, "Questie", "aceconsole", "Quest data finished loading", nil, { type = "status" })
    add(21, "Bagnon", "popup", "Reset all bag settings?", "This cannot be undone.", { type = "question" })
    add(14, "SilverDragon", "libsink", "Rare seen: Gorefang", "Silverpine Forest, 57, 24", { urgency = "high", category = "world" })
    add(6, "DBM", "raid", "Molten Blast soon", nil, { category = "combat" })
    add(2, "KeepThat", "chat", "Diese sehr lange Überschrift passt nicht in eine einzige Zeile des Fensters und wird gekürzt", ("Der vollständige Text steht in den Einzelheiten. "):rep(4))
    clock = 1000000000
    ns.Interest.login = true
    for _, l in ipairs({ "Profile in use: Default.", "414 guides are loaded.", "Type /guide for help." }) do add(0, "RestedXP Guides", "chat", l) end
    ns.Interest.login = nil
    W.Show(); ctx.advance(0.3); ctx.capture("list")
    for _, id in ipairs({ "chat", "guess" }) do W.Go(id); ctx.advance(0.3); ctx.capture("drawer-" .. id) end; W.Go("alert"); ctx.advance(0.3)
    local p = W.Parts()
    local function open(title)
        for _, b in ipairs(p.list.buttons) do
            if b:IsShown() and b.boundRow and b.boundRow.row and b.boundRow.row.entry.title:find(title, 1, true) then b:Click(); ctx.advance(0.3); return end
        end
        error("no row " .. title)
    end
    open("Rare seen"); ctx.capture("details")
    open("Diese sehr"); ctx.capture("details-long")
    open("reagents"); ctx.capture("details-unknown")
    p.rule.urgency.buttons[1]:Click(); ctx.advance(0.2); ctx.capture("menu"); p.menu.Close()
    p.drawer.Close()
    p.tools.by.buttons[2]:Click(); ctx.advance(0.3); ctx.capture("by-addon")
    p.tools.by.buttons[1]:Click(); W.hidden = true; W.Refresh(); ctx.advance(0.3); ctx.capture("hidden")
    W.view.frame:SetSize(360, 460); ctx.advance(0.3); ctx.capture("narrow")
    open("Rare seen"); ctx.capture("narrow-details")
    W.view.frame:SetSize(800, 620)
    for i = 1, 3 do add(0, "RestedXP Guides", "chat", "RestedXP Guides: Targeting macro updated with: " .. ({ "Dink", "Khara", "Harick" })[i]) end
    W.hidden = nil; W.Refresh(); ctx.advance(0.3); W.Parts().list.buttons[1]:Click(); ctx.advance(0.3); ctx.capture("stack"); W.Parts().list.buttons[1]:Click(); ctx.advance(0.3)
    W.view.Close()
    local join = LibStub("LibThatThat-1.0").RegisterNotices
    for id, category in pairs({ SellThat = "money", KeepThat = "loot" }) do assert(join(id, { title = id, saved = {}, category = category })) end
    ns.Settings.Open("screen"); ctx.advance(0.3); ctx.capture("settings-screen-top")
    local N = ns.OnScreen
    N.handle.SetDisplay("combat", { scale = 1.2 }); N.handle.SetCategory("combat", { display = "combat", maximum = "high" }); N.handle.SetCategory("loot", { muted = true }); N.Toggle("combat"); ctx.advance(0.3)
    local scroll = ns.Settings.window.form.frame
    while scroll and not scroll.SetVerticalScroll do scroll = scroll:GetParent() end
    if scroll then scroll:SetVerticalScroll(330); ctx.advance(0.1); ctx.capture("settings-screen-category"); N.Toggle("combat"); ctx.advance(0.3); scroll:SetVerticalScroll(ns.Settings.window.form.frame:GetHeight() - 330); ctx.advance(0.1); ctx.capture("settings-screen-end") end
    N.handle.SetAddon("KeepThat", { detached = true, scale = 1.2 }); ctx.advance(0.3)
    if scroll then scroll:SetVerticalScroll(ns.Settings.window.form.frame:GetHeight() - 330); ctx.advance(0.1); ctx.capture("settings-screen-addon") end
    N.handle.SetAddon("KeepThat", { detached = false, scale = false })
    for _, page in ipairs({ "home", "sources", "advanced", "about" }) do ns.Settings.Open(page); ctx.advance(0.3); ctx.capture("settings-" .. page) end
    ns.Settings.window.tabs.buttons[2]:Click(); ctx.advance(0.3); ctx.capture("settings-cli"); ns.Settings.Open("screen"); ctx.advance(0.3)
    N.Arrange("corner"); if scroll then scroll:SetVerticalScroll(0) end; ctx.advance(0.5); ctx.capture("settings-screen-quick")
    for _, page in ipairs({ "home", "sources", "appearance", "advanced", "about" }) do ns.Settings.Open(page); ctx.advance(0.3); ctx.capture("settings-" .. page) end
    ns.Settings.Open("appearance"); ctx.advance(0.3); ns.Settings.window.tabs.buttons[2]:Click(); ctx.advance(0.3); ctx.capture("settings-appearance-notices")
    scroll = ns.Settings.window.form.frame
    while scroll and not scroll.SetVerticalScroll do scroll = scroll:GetParent() end
    if scroll then scroll:SetVerticalScroll(400); ctx.advance(0.1); ctx.capture("settings-appearance-notices-end"); scroll:SetVerticalScroll(0) end
end)

ct.test("screens of the catch-up", {}, function(ctx)
    local ns = ctx.ns
    local S, U, M = ns.Store, ns.CatchUp, ns.Moments
    local clock = 1000000000
    S.now = function() return clock end
    ns.Interest.login = nil
    S.Load(); S.Clear()
    ctx.combat(true)
    local function add(title, more)
        clock = clock + 7
        local n = { addon = "RareFinder", method = "chat", title = title, moment = M.Id() }
        for k, v in pairs(more or {}) do n[k] = v end
        return assert(S.Add(n))
    end
    S.Keep(add("You won a ring. Trade it within 2 hours", { addon = "LootMaster", key = "ring", urgency = "normal" }), "addon", clock + 7080)
    add("Kept 4 Runecloth", { addon = "KeepThat", urgency = "low" }); add("Next: talk to the innkeeper", { addon = "GuideHelper", urgency = "low" })
    add("Your city is under attack", { addon = "GuildAlarm", urgency = "emergency" })
    add("Rare enemy nearby: Old Cliff Jumper", { urgency = "high" }); for _ = 1, 3 do add("Bags are almost full", { addon = "KeepThat" }) end
    add("Diese sehr lange Überschrift passt nicht in eine einzige Zeile des schmalen Fensters und bricht um", { addon = "KeepThat" })
    ctx.combat(false); ctx.advance(M.SETTLE + 0.5); ctx.capture("reminder")
    U.Parts().reminder.button:Click(); ctx.advance(0.5); ctx.capture("catchup")
    M.Look(); U.Refresh(); ctx.advance(0.3); ctx.capture("catchup-needs")
    for _, n in ipairs(S.Needs()) do S.Done(n.nr, "player") end
    U.Refresh(); ctx.advance(0.3); ctx.capture("catchup-empty"); U.Close()
    S.account.panelSide = "left"; add("One more", { urgency = "high" }); U.Open(); ctx.advance(0.5); ctx.capture("catchup-left"); U.Close()
    ns.Settings.Open("screen"); ctx.advance(0.3); ctx.capture("settings-screen-remind")
end)

local ct = ...

local function start(ctx)
    local ns, clock = ctx.ns, { at = 1000000000 }
    ns.Store.now = function() return clock.at end
    ns.Interest.login = nil -- the time after a login is over
    ns.Store.Load(); ns.Store.Clear()
    return ns.Store, ns.Window, clock
end
local function note(addon, title, more)
    local n = { addon = addon, method = "chat", title = title }
    for k, v in pairs(more or {}) do n[k] = v end
    return n
end
-- What the visible rows say, from top to bottom.
local function shown(ctx)
    ctx.advance(0.6)
    local out = {}
    for _, b in ipairs(ctx.ns.Window.Parts().list.buttons) do
        local row = b:IsShown() and b.boundRow
        if row then out[#out + 1] = row.text or row.row.entry.title end
    end
    return table.concat(out, " / ")
end
local function click(ctx, title)
    for _, b in ipairs(ctx.ns.Window.Parts().list.buttons) do
        local row = b:IsShown() and b.boundRow
        if row and (row.text or row.row.entry.title):find(title, 1, true) then b:Click(); ctx.advance(0.1); return end
    end
    error("no row " .. title)
end
local function pick(ctx, control, title)
    control.buttons[1]:Click(); ctx.advance(0.1)
    for _, b in ipairs(ctx.ns.Window.Parts().menu.buttons) do
        if b:IsShown() and b.title:GetText():find(title, 1, true) then b:Click(); ctx.advance(0.1); return end
    end
    error("no choice " .. title)
end
local strict = { failOnError = true }

ct.test("window: new notices come first, and closing marks them as read", strict, function(ctx)
    local S, W, clock = start(ctx)
    S.Add(note("SellThat", "old")); clock.at = clock.at + 60
    W.Show(); ctx.eq(shown(ctx), "old", "all new, so no line"); W.view.Close()
    S.Add(note("DBM", "new"))
    W.Show(); ctx.eq(shown(ctx), "new / You last looked here / old", "with a line")
    ctx.ok(W.Parts().text.sum:GetText():find("1 new notice from 1 addon.", 1, true), W.Parts().text.sum:GetText())
    W.view.Close(); W.Show()
    ctx.eq(shown(ctx), "Nothing new since you last looked / new / old", "after closing")
end)

ct.test("window: a notice that arrives while it is open appears", strict, function(ctx)
    local S, W = start(ctx)
    W.Show(); ctx.ok(W.Parts().text.none:IsShown(), "empty message")
    S.Add(note("DBM", "now")); ctx.eq(shown(ctx), "now", "shown"); ctx.ok(not W.Parts().text.none:IsShown(), "no empty message")
end)

ct.test("window: folded lines are one click away, and search finds them", strict, function(ctx)
    local S, W = start(ctx)
    ctx.ns.Interest.login = true; S.Add(note("Guide", "loaded")); S.Add(note("Bags", "ready")); ctx.ns.Interest.login = nil
    S.Add(note("Water", "low"))
    W.Show(); ctx.eq(shown(ctx), "low / At login (2)", "folded")
    click(ctx, "At login"); ctx.eq(shown(ctx), "low / At login (2) / ready / loaded", "open")
    click(ctx, "loaded"); ctx.ok(W.Parts().text.from:GetText():find("folded", 1, true), "says why")
    W.Parts().rule.hide.buttons[2]:Click(); ctx.eq(shown(ctx), "low / loaded / At login (1) / ready", "always show")
    W.Parts().foot.undo.buttons[1]:Click(); ctx.eq(shown(ctx), "low / At login (2) / ready / loaded", "undo")
    click(ctx, "At login"); W.filter.search = "ready"; W.Refresh(); ctx.eq(shown(ctx), "ready", "search")
    W.Parts().tools.by.buttons[2]:Click(); ctx.eq(shown(ctx), "Bags (1) / ready", "search counts as the badge does")
    S.Clear(); S.Add(note("Bags", "Got |Hitem:1::|h[A]|h")); S.Add(note("Bags", "Got |Hitem:2::|h[B]|h")); W.filter.search = "got"; W.Refresh(); shown(ctx)
    ctx.eq(S.Summary().new, 0, "a receipt"); ctx.eq(W.Parts().list.buttons[1].boundRow.text, "Bags (2)", "no marks for it")
    S.Clear(); S.Add(note("Guide", "Step 1")); S.Add(note("Guide", "Step 2")); W.filter.search = "step"; W.Refresh(); shown(ctx)
    ctx.eq(W.Parts().list.buttons[1].boundRow.text, "Guide (2, 1 new)", "one mark, as the badge counts")
end)

ct.test("window: a row that stands for several opens, and each has its own details", strict, function(ctx)
    local S, W = start(ctx)
    for i = 1, 3 do S.Add(note("Guide", "Step " .. i, { detail = "detail " .. i })) end
    W.Show(); ctx.eq(shown(ctx), "Step 3", "one row"); click(ctx, "Step 3"); ctx.eq(shown(ctx), "Step 3 / Step 2 / Step 1", "open")
    click(ctx, "Step 1"); ctx.eq(W.Parts().text.detail:GetText(), "detail 1", "own details")
    local id = W.selected
    S.Add(note("Guide", "Step 4")); ctx.eq(shown(ctx), "Step 4 / Step 3 / Step 2 / Step 1", "a newer one leads"); ctx.eq(W.selected, id, "the same row is selected")
    click(ctx, "Step 4"); click(ctx, "Step 4"); ctx.eq(shown(ctx), "Step 4", "closed")
    W.Parts().tools.by.buttons[2]:Click(); ctx.eq(shown(ctx), "Guide (1, 1 new) / Step 4", "by addon counts the same")
end)

ct.test("window: a title does not repeat its sender", strict, function(ctx)
    local S, W = start(ctx)
    local function says(addon, title)
        S.Clear(); S.Add(note(addon, title)); W.Show(); shown(ctx)
        return W.Parts().list.buttons[1].missedThat.title:GetText()
    end
    ctx.eq(says("SellThat", "[SellThat] Check 1 sale."), "Check 1 sale.", "brackets")
    ctx.eq(says("ZygorGuidesViewerClassic", "|cffff0000Zygor Guides Viewer|r: Ready"), "Ready", "a longer folder name")
    ctx.eq(says("DBM", "Pull: 5"), "Pull: 5", "another word"); ctx.eq(says(nil, "DBM: 5"), "DBM: 5", "sender unknown")
    click(ctx, "DBM"); ctx.eq(W.Parts().text.title:GetText(), "DBM: 5", "details")
end)

ct.test("window: by addon, and closing a group", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("DBM", "a")); S.Add(note("SellThat", "b")); S.Add(note(nil, "c")); S.Add(note("DBM", "d"))
    W.Show(); W.Parts().tools.by.buttons[2]:Click()
    ctx.eq(shown(ctx), "DBM (2, 2 new) / d / a / Unknown addon (1, 1 new) / c / SellThat (1, 1 new) / b", "groups")
    click(ctx, "DBM (2"); ctx.eq(shown(ctx), "DBM (2, 2 new) / Unknown addon (1, 1 new) / c / SellThat (1, 1 new) / b", "closed")
end)

ct.test("window: search and filters", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("DBM", "Fire", { urgency = "high", category = "combat" })); S.Add(note("SellThat", "Sold", { category = "money" }))
    S.Add(note(nil, "Low on arrows", { category = "hunting" })); S.Add(note("Bagnon", "Failed", { type = "error" }))
    W.Show(); shown(ctx)
    local p = W.Parts()
    local function check(want, what) ctx.eq(shown(ctx), want, what); p.tools.clear.buttons[1]:Click(); ctx.advance(0.1) end
    local box = p.tools.search.inputs.value
    box:SetFocus(); ctx.type(box, "arrows"); W.Refresh(); ctx.eq(box:GetText(), "arrows", "a refresh keeps what is typed"); ctx.advance(0.5)
    ctx.ok(box:HasFocus(), "typing can go on")
    check("Low on arrows", "search"); ctx.eq(box:GetText(), "", "clear empties the search")
    pick(ctx, p.tools.addon, "Unknown addon"); check("Low on arrows", "unknown addon")
    pick(ctx, p.tools.addon, "SellThat"); ctx.eq(p.tools.addon.GetText(), "SellThat", "the button says it"); check("Sold", "addon")
    pick(ctx, p.tools.type, "Error"); check("Failed", "type")
    pick(ctx, p.tools.urgency, "High or higher"); check("Fire", "urgency")
    pick(ctx, p.tools.category, "hunting"); check("Low on arrows", "a category this version does not know")
    pick(ctx, p.tools.category, "Combat"); pick(ctx, p.tools.category, "All categories")
    ctx.eq(shown(ctx), "Failed / Low on arrows / Sold / Fire", "nothing filtered")
end)

ct.test("window: hide an addon from a notice, and undo", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("DBM", "one")); S.Add(note("SellThat", "two")); S.Add(note("DBM", "help", { type = "reply" }))
    W.Show(); ctx.eq(shown(ctx), "two / one", "command replies are hidden")
    click(ctx, "one")
    local p = W.Parts()
    ctx.ok(p.drawer.frame:IsShown(), "details")
    p.rule.hide.buttons[3]:Click(); ctx.eq(tostring(ctx.ns.Minimap.button.count:GetText()), "1", "the button counts one less")
    ctx.eq(shown(ctx), "two", "hidden")
    p.foot.undo.buttons[1]:Click(); ctx.eq(shown(ctx), "two / one", "undone")
    p.rule.hide.buttons[3]:Click(); p.rule.hide.buttons[1]:Click()
    ctx.eq(shown(ctx), "two / one", "shown again, and command replies are still hidden")
    ctx.eq(next(MissedThatDB.rules.addon), nil, "no rule is left")
end)

ct.test("window: show one command reply, and rules for lines like it", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("DBM", "help 1", { type = "reply" })); S.Add(note("DBM", "version", { type = "reply" })); S.Add(note("DBM", "pull"))
    W.Show(); shown(ctx)
    local p = W.Parts()
    p.foot.hidden.buttons[1]:Click(); ctx.eq(shown(ctx), "pull / version / help 1", "all")
    click(ctx, "help 1"); p.rule.scope.buttons[2]:Click(); p.rule.hide.buttons[2]:Click()
    p.drawer.Close(); ctx.ok(p.foot.undo.frame:IsShown(), "undo")
    click(ctx, "pull"); ctx.ok(p.foot.undo.frame:IsShown(), "undo stays while looking around"); p.drawer.Close()
    p.foot.hidden.buttons[1]:Click(); ctx.eq(shown(ctx), "pull / help 1", "only lines like it")
end)

ct.test("window: repeats, urgency and category from a notice", strict, function(ctx)
    local S, W, clock = start(ctx)
    for _ = 1, 3 do S.Add(note("Questie", "loaded")); clock.at = clock.at + 60 end
    W.Show(); ctx.eq(shown(ctx), "loaded", "grouped"); click(ctx, "loaded")
    local p = W.Parts()
    p.rule.group.buttons[2]:Click(); ctx.eq(shown(ctx), "loaded / loaded / loaded", "one by one")
    p.rule.group.buttons[1]:Click(); ctx.eq(shown(ctx), "loaded", "grouped again")
    pick(ctx, p.rule.urgency, "Emergency"); pick(ctx, p.rule.category, "Quests")
    local e = S.View()[1].entry
    ctx.eq(S.Urgency(e), "emergency", "urgency"); ctx.eq(S.Category(e), "quests", "category")
    ctx.eq(p.rule.category.GetText(), "Quests", "the button says it")
    pick(ctx, p.rule.urgency, "As sent"); ctx.eq(S.Urgency(e), "normal", "as sent")
end)

ct.test("window: an unknown sender gets rules for lines like it only", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note(nil, "5 arrows left")); S.Add(note(nil, "other"))
    W.Show(); shown(ctx); click(ctx, "arrows")
    local p = W.Parts()
    ctx.ok(not p.rule.scope.frame:IsShown(), "no choice of scope")
    p.rule.hide.buttons[3]:Click(); ctx.eq(shown(ctx), "other", "only that kind")
end)

ct.test("window: its place is kept, and logging out counts as closing", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("DBM", "one"))
    W.Show(); W.view.frame:SetSize(700, 500); ctx.fire("PLAYER_LOGOUT")
    ctx.eq(MissedThatDB.window.width, 700, "width"); ctx.eq(S.Summary().new, 0, "read")
    ctx.reload()
    ctx.ns.Window.Show(); ctx.eq(math.floor(ctx.ns.Window.view.frame:GetWidth() + 0.5), 700, "width after a reload")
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
end)

ct.test("window: a rule menu does not outlive its notice", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("DBM", "one")); S.Add(note("SellThat", "two"))
    W.Show(); shown(ctx); click(ctx, "one")
    local p = W.Parts()
    p.rule.urgency.buttons[1]:Click(); ctx.ok(p.menu.frame:IsShown(), "open")
    p.drawer.Close(); ctx.ok(not p.menu.frame:IsShown(), "closed with the details")
    click(ctx, "one"); p.rule.urgency.buttons[1]:Click()
    W.entry = S.View()[1].entry -- another notice, however that came about
    for _, b in ipairs(p.menu.buttons) do if b:IsShown() and b.title:GetText():find("Emergency", 1, true) then b:Click(); break end end
    ctx.eq(next(MissedThatDB.rules.addon), nil, "no rule for the wrong addon")
end)

ct.test("window: a notice that expires closes its details", strict, function(ctx)
    local S, W, clock = start(ctx)
    S.Add(note("DBM", "old")); clock.at = clock.at + 3600; S.Add(note("DBM", "young"))
    W.Show(); shown(ctx); click(ctx, "old")
    clock.at = clock.at + S.keep - 60; W.Refresh()
    ctx.eq(shown(ctx), "young", "expired"); ctx.ok(not W.Parts().drawer.frame:IsShown(), "closed"); ctx.eq(W.entry, nil, "nothing selected")
end)

ct.test("window: the list stays in place when notices arrive", strict, function(ctx)
    local S, W = start(ctx)
    for i = 1, 60 do S.Add(note("DBM", "line " .. string.char(65 + i % 26, 65 + math.floor(i / 26)))) end
    W.Show(); shown(ctx)
    local list = W.Parts().list
    list.scroll:SetVerticalScroll(920)
    local id = list.Anchor()
    for i = 1, 5 do S.Add(note("DBM", "more " .. i)) end
    ctx.advance(0.6); ctx.eq(list.Anchor(), id, "the same row is on top")
end)

ct.test("window: repeats in the same second are told apart, and new ones come first", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("DBM", "A")); S.Look(); S.Add(note("DBM", "B")); S.Add(note("DBM", "A"))
    S.SetRule(S.View()[1].entry, "addon", "group", false)
    W.Show(); ctx.eq(shown(ctx), "A / B / You last looked here / A", "order")
    local list = W.Parts().list
    list.buttons[4]:Click(); ctx.advance(0.1)
    local id = list.buttons[4].boundRow.id
    ctx.eq(W.selected, id, "the row that was clicked")
    S.Add(note("DBM", "A")); shown(ctx); ctx.eq(W.selected, id, "the same one after another repeat")
end)

ct.test("window: at most two refreshes a second", strict, function(ctx)
    local S, W = start(ctx)
    W.Show(); ctx.advance(1)
    local real, n = W.Refresh, 0
    W.Refresh = function() n = n + 1; return real() end
    S.Add(note("DBM", "a")); ctx.ns.Changed(true); n = 0
    for i = 1, 20 do S.Add(note("DBM", "b" .. i)); ctx.advance(0.05) end
    ctx.ok(n <= 2, n .. " refreshes")
end)

ct.test("window: a full history opens, and every size and page draws", strict, function(ctx)
    local S, W = start(ctx)
    for i = 1, 5000 do S.Add(note("Addon" .. i % 40, "line " .. i, { detail = ("word "):rep(i % 60), type = i % 9 == 0 and "reply" or nil })) end
    W.Show(); click(ctx, "line 4999")
    for _, size in ipairs({ { 340, 340 }, { 500, 400 }, { 1200, 800 } }) do
        W.view.frame:SetSize(unpack(size)); W.Show(); ctx.advance(0.1)
        local p = W.Parts()
        p.tools.by.buttons[2]:Click(); p.tools.by.buttons[1]:Click()
        ctx.ok(p.list.frame:GetHeight() >= 160, "room for the list at " .. size[1])
        ctx.ok(p.list.frame:GetBottom() >= p.foot.hidden.frame:GetTop(), "the list ends above the buttons at " .. size[1])
        p.list.buttons[2]:Click(); ctx.advance(0.1); ctx.ok(p.drawer.frame:GetHeight() >= 160, "room for details"); p.drawer.Close()
    end
end)

ct.test("window: hidden notices can be hidden again after the last one gets a rule", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("DBM", "help", { type = "reply" }))
    W.Show(); shown(ctx)
    local p = W.Parts()
    ctx.ok(p.foot.hidden.frame:IsShown(), "offered"); p.foot.hidden.buttons[1]:Click(); shown(ctx)
    click(ctx, "help"); p.rule.scope.buttons[2]:Click(); p.rule.hide.buttons[2]:Click(); shown(ctx)
    ctx.ok(p.foot.hidden.frame:IsShown(), "still offered"); p.foot.hidden.buttons[1]:Click()
    S.Add(note("DBM", "version", { type = "reply" })); ctx.eq(shown(ctx), "help", "other replies are hidden")
end)

ct.test("window: the default of a rule says what it does", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("DBM", "one")); W.Show(); shown(ctx); click(ctx, "one")
    local p = W.Parts()
    ctx.eq(p.rule.urgency.GetText(), "As sent (Normal)", "as sent"); pick(ctx, p.rule.urgency, "Emergency")
    p.rule.scope.buttons[2]:Click(); ctx.eq(p.rule.urgency.GetText(), "As for the addon (Emergency)", "from the addon")
end)

ct.test("window: a second click on a choice closes its menu", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("DBM", "one")); W.Show()
    local parts = W.Parts()
    local first, second = parts.tools.addon.buttons[1], parts.tools.type.buttons[1]
    first:Click(); ctx.ok(parts.menu.frame:IsShown(), "opens")
    first:Click(); ctx.ok(not parts.menu.frame:IsShown(), "closes")
    first:Click(); second:Click(); ctx.ok(parts.menu.frame:IsShown(), "another choice opens its own menu")
    second:Click(); ctx.ok(not parts.menu.frame:IsShown(), "and closes it")
end)

ct.test("window: every line of an opened group shows who sent it", strict, function(ctx)
    local S, W = start(ctx)
    for _, item in ipairs({ "Pelt", "Fang", "Claw" }) do
        S.Add(note("Zygor", "Sold |cffffffff|Hitem:1|h[" .. item .. "]|h|r")); ctx.advance(0.1)
    end
    W.by = "addon"; W.Show(); shown(ctx)
    click(ctx, "Sold"); shown(ctx)
    local parts = 0
    for _, b in ipairs(W.Parts().list.buttons) do
        local row, m = b:IsShown() and b.boundRow, b.missedThat
        if row and row.part then
            parts = parts + 1
            ctx.ok(m.pic:IsShown() or m.letter:IsShown() and m.tile:IsShown(), "icon or letter")
        end
    end
    ctx.ok(parts > 0, "the group is open")
end)

ct.test("window: the exact time is in the details and under the mouse", strict, function(ctx)
    local S, W, clock = start(ctx)
    local first = clock.at
    S.Add(note("DBM", "one")); clock.at = clock.at + 300
    S.Add(note("DBM", "one")); clock.at = clock.at + 300
    W.Show(); shown(ctx); click(ctx, "one")
    local said = W.Parts().text.from:GetText()
    for _, at in ipairs({ first, first + 300 }) do ctx.ok(said:find(date("%Y-%m-%d %H:%M:%S", at), 1, true), said) end
    ctx.ok(said:find("5 min ago", 1, true), said)
    for _, b in ipairs(W.Parts().list.buttons) do
        if b:IsShown() and b.boundRow and b.boundRow.kind == "notice" then
            local hover = b.missedThat.hover
            hover:GetScript("OnEnter")(hover)
            ctx.ok(GameTooltip:IsShown() and GameTooltip:IsOwned(hover), "tooltip")
            ctx.eq(GameTooltipTextLeft1:GetText(), date("%Y-%m-%d %H:%M:%S", first + 300), "exact time")
            hover:GetScript("OnLeave")(hover); ctx.ok(not GameTooltip:IsShown(), "gone")
            return
        end
    end
    error("no notice row")
end)

ct.test("window: the time since a notice moves on while the window is open", strict, function(ctx)
    local S, W, clock = start(ctx)
    S.Add(note("DBM", "one")); W.Show(); shown(ctx)
    local function age()
        for _, b in ipairs(W.Parts().list.buttons) do
            if b:IsShown() and b.boundRow and b.boundRow.kind == "notice" then return b.missedThat.at:GetText() end
        end
    end
    ctx.eq(age(), "now", "at first")
    clock.at = clock.at + 120; ctx.advance(31)
    ctx.eq(age(), "2 min ago", "without a new notice")
    W.view.Close(); clock.at = clock.at + 600; ctx.advance(31)
    W.Show(); ctx.eq(age(), "12 min ago", "after reopening")
end)

ct.test("window: a line another addon prints appears while the window is open, in both lists", strict, function(ctx)
    local S, W = start(ctx)
    W.Show()
    for i, by in ipairs({ "time", "addon" }) do
        W.by = by; W.Refresh()
        S.Add(note("DBM", "live " .. (i == 1 and "first" or "second")))
        ctx.ok(shown(ctx):find("live " .. (i == 1 and "first" or "second"), 1, true), by)
    end
end)

-- The rows of the history window: groups, details and times.
local ct = ...
local H = require("window_helpers")
local start, note, shown, click, strict = H.start, H.note, H.shown, H.click, H.strict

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

ct.test("window: a written bar stays a bar in the row and in the details", strict, function(ctx)
    local S, W = start(ctx)
    for _, text in ipairs({ "a ||cffff0000x", "b ||Hitem:1" }) do
        S.Clear(); S.Add(note("DBM", text, { detail = text })); W.Show(); shown(ctx)
        local m = W.Parts().list.buttons[1].missedThat
        ctx.eq(m.title:GetText(), text, "title in the row"); ctx.eq(m.detail:GetText(), text, "detail in the row")
        click(ctx, text); ctx.eq(W.Parts().text.title:GetText(), text, "title"); ctx.eq(W.Parts().text.detail:GetText(), text, "detail")
        W.view.Close()
    end
end)

ct.test("window: by addon, and closing a group", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("DBM", "a")); S.Add(note("SellThat", "b")); S.Add(note(nil, "c")); S.Add(note("DBM", "d"))
    W.Show(); W.Parts().tools.by.buttons[2]:Click()
    ctx.eq(shown(ctx), "DBM (2, 2 new) / d / a / Unknown addon (1, 1 new) / c / SellThat (1, 1 new) / b", "groups")
    click(ctx, "DBM (2"); ctx.eq(shown(ctx), "DBM (2, 2 new) / Unknown addon (1, 1 new) / c / SellThat (1, 1 new) / b", "closed")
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
    list.scroll:SetVerticalScroll(1240)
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

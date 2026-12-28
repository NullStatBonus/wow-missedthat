-- What the history window lists, and search.
local ct = ...
local H = require("window_helpers")
local start, note, shown, click, pick, go, strict = H.start, H.note, H.shown, H.click, H.pick, H.go, H.strict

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

ct.test("window: each drawer holds its lines, and search finds them all", strict, function(ctx)
    local S, W = start(ctx)
    ctx.ns.Interest.login = true; S.Add(note("Guide", "loaded")); S.Add(note("Bags", "ready")); ctx.ns.Interest.login = nil
    S.Add(note("Water", "low")); S.Add(note("Bags", "usage", { type = "reply" })); S.Add(note("Bags", "failed", { type = "error" }))
    W.Show(); ctx.eq(shown(ctx), "low", "alerts first")
    local said = {}
    for _, b in ipairs(W.Parts().rail.buttons) do if b:IsShown() and b.boundRow then said[#said + 1] = b.missedThat.name:GetText() .. " " .. b.missedThat.count:GetText() end end
    ctx.eq(table.concat(said, ", "), "Alerts 1, Errors 1, Replies 1, Chatter 2, Guesses 1", "the list on the left")
    W.Parts().rail.buttons[4]:Click(); ctx.eq(shown(ctx), "ready / loaded", "chatter")
    ctx.ok(W.Parts().list.buttons[1].missedThat.why:GetText():find("log in", 1, true), "a row says why")
    go(ctx, "reply"); ctx.eq(shown(ctx), "usage", "replies"); go(ctx, "error"); ctx.eq(shown(ctx), "failed", "errors")
    W.filter.search = "ready"; W.Refresh(); ctx.eq(shown(ctx), "ready", "search")
    ctx.ok(W.Parts().list.buttons[1].missedThat.why:GetText():find("In Chatter.", 1, true), "and says where")
    W.Parts().tools.by.buttons[2]:Click(); ctx.eq(shown(ctx), "Bags (1) / ready", "search counts as the badge does")
    S.Clear(); S.Add(note("Bags", "Got |Hitem:1::|h[A]|h")); S.Add(note("Bags", "Got |Hitem:2::|h[B]|h")); W.filter.search = "got"; W.Refresh(); shown(ctx)
    ctx.eq(S.Summary().new, 0, "a receipt"); ctx.eq(W.Parts().list.buttons[1].boundRow.text, "Bags (2)", "no marks for it")
    S.Clear(); S.Add(note("Guide", "Step 1")); S.Add(note("Guide", "Step 2")); W.filter.search = "step"; W.Refresh(); shown(ctx)
    ctx.eq(W.Parts().list.buttons[1].boundRow.text, "Guide (2, 1 new)", "one mark, as the badge counts")
end)

ct.test("window: only what came while the player was busy", strict, function(ctx)
    local S, W = start(ctx)
    S.Add(note("A", "calm")); ctx.combat(true); S.Add(note("A", "in the fight")); ctx.combat(false)
    W.Show(); ctx.eq(shown(ctx), "in the fight / calm", "both")
    W.Parts().tools.busy.buttons[1]:Click(); ctx.eq(shown(ctx), "in the fight", "busy")
    W.Parts().tools.busy.buttons[1]:Click(); ctx.eq(shown(ctx), "in the fight / calm", "both again")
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
    ctx.eq(shown(ctx), "Low on arrows / Sold / Fire", "nothing filtered")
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
    S.Add(note("Quiet", "muted", { result = "muted" }))
    for i = 1, 4999 do S.Add(note("Addon" .. i % 40, "line " .. i, { detail = ("word "):rep(i % 60), type = i % 9 == 0 and "reply" or nil })) end
    W.Show(); click(ctx, "line 4999")
    for _, size in ipairs({ { 340, 340 }, { 500, 400 }, { 1200, 800 } }) do
        W.view.frame:SetSize(unpack(size)); W.Show(); ctx.advance(0.1)
        local p = W.Parts()
        p.tools.by.buttons[2]:Click(); p.tools.by.buttons[1]:Click()
        ctx.ok(p.list.frame:GetHeight() >= 160, "room for the list at " .. size[1])
        ctx.ok(p.foot.hidden.frame:IsShown() and p.list.frame:GetBottom() >= p.foot.hidden.frame:GetTop(), "the list ends above the buttons at " .. size[1])
        p.list.buttons[2]:Click(); ctx.advance(0.1); ctx.ok(p.drawer.frame:GetHeight() >= 160, "room for details"); p.drawer.Close()
    end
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

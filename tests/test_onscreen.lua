-- The page "On screen", with the shared notices of the embedded LibThatThat.
local ct = ...
local H = require("onscreen_helpers")
local open, field, choose, group, groupOf, switch, layout, find, shown, join = H.open, H.field, H.choose, H.group, H.groupOf, H.switch, H.layout, H.find, H.shown, H.join
local strict = { failOnError = true }

ct.test("on screen: the look of all notices is saved for the account", strict, function(ctx)
    local N = open(ctx)
    ctx.eq(ctx.ns.Settings.window.id, "screen", "page"); ctx.ok(shown(ctx, "None of your addons"), "says that nothing sends yet")
    N.Set("look", nil, { rows = 5 }); N.Set("look", nil, { scale = 1.2 }); N.Set("look", nil, { grow = "up" })
    local all = N.Get()
    ctx.eq(all.rows, 5, "rows"); ctx.eq(all.scale, 1.2, "size"); ctx.eq(all.grow, "up", "direction")
    N.Set("look", nil, { grow = false }); ctx.eq(N.Get().grow, nil, "back to automatic"); ctx.eq(N.Get().rows, 5, "the rest stays")
    ctx.eq(MissedThatDB.notices.shared.rows, 5, "saved")
    for _, title in ipairs({ "Size", "Stack direction", "Show at once", "Move" }) do ctx.ok(not shown(ctx, title), title .. " is only on the Notices tab") end
    N.OpenNotices(); ctx.advance(0.3); local O = ctx.ns.Settings
    ctx.eq(O.window.id, "appearance", "the button leads there"); ctx.eq(O.tab, "notices", "to that tab"); ctx.ok(find(O.window, "Stack direction"), "with the look of the main group")
    O.Open("home"); O.Open("appearance"); ctx.eq(O.tab, nil, "later the page starts with its first tab")
end)

ct.test("on screen: mute from the closed row, and the urgency limit", strict, function(ctx)
    local N = open(ctx); local src = join("SellThat", "money")
    N.Toggle("money"); choose(ctx, "money.maximum", "Low"); ctx.eq(N.Get().categories.money.maximum, "low", "limit")
    N.Toggle("money"); ctx.ok(field(ctx, "money").name.buttons[1].title:GetText():find("Sales and money: Up to Low", 1, true), "said in the closed row")
    switch(ctx, "money"); ctx.eq(N.Get().categories.money.muted, true, "muted"); ctx.eq(N.Get().categories.money.maximum, "low", "the limit stays")
    ctx.eq(select(2, src.Send({ type = "sold", title = "3 sold" })), "muted", "not shown"); ctx.ok(find(ctx.ns.Settings.window, "0 separate, 1 muted"), "counted")
    switch(ctx, "money"); ctx.ok(not N.Get().categories.money.muted, "shown again")
    N.Toggle("money"); choose(ctx, "money.maximum", "No limit"); ctx.eq(N.Get().categories.money.maximum, nil, "no limit")
end)

ct.test("on screen: samples are never saved and MissedThat is not one of the addons", strict, function(ctx)
    local N, S = open(ctx), ctx.ns.Store
    ctx.advance(25); ctx.ns.Capture.Scan(); local count = #S.View({ hidden = true })
    local ended; local h = LibStub("LibThatThat-1.0").ObserveNotices("Test", function(event, r) if r.type == "sample" and event ~= "shown" then ended = event end end)
    ctx.eq(N.Sample(), true, "sent"); ctx.advance(6); ctx.eq(ended, nil, "still there")
    ctx.advance(5); ctx.eq(ended, "expired", "gone after 8 seconds"); h.Release(); ctx.advance(19)
    ctx.eq(#S.View({ hidden = true }), count, "not saved"); ctx.eq(next(N.Get().sources), nil, "not listed"); ctx.ok(shown(ctx, "None of your addons"), "still says that no addon sends")
    for _, c in ipairs(ctx.ns.CATEGORIES) do N.Set("category", c, { muted = true }) end
    ctx.eq(N.Sample(), false, "nothing to show when all is muted")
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

ct.test("on screen: what other addons and later versions chose stays, and does not break the page", strict, function(ctx)
    local N = open(ctx); join("SellThat", "money")
    N.handle.SetDisplay("pets", {}); N.handle.SetCategory("pets", { display = "pets" }); N.handle.SetAddon("SellThat", { category = "crafting" })
    group(ctx, "combat", "With pets"); group(ctx, "combat", "With the others")
    ctx.ok(N.Get().displays.pets, "the place of another category stays")
    ctx.eq(field(ctx, "addon.category").control.title:GetText(), "crafting", "its name is shown")
    MissedThatDB.notices.shared.categories.combat = { maximum = "critical" }; MissedThatDB.notices.shared.revision = 1e6; MissedThatDB.notices.shared.changed = 9e9
    N.handle.Release(); N.handle = nil; N.Join(); ctx.ns.Settings.window.Refresh()
    ctx.eq(N.Limit("combat"), nil, "an unknown level counts as none")
    ctx.eq(N.Set("category", "combat", { muted = true }), true, "still possible"); ctx.eq(MissedThatDB.notices.shared.categories.combat.maximum, "critical", "and it stays saved")
end)

ct.test("on screen: nothing can be changed while MissedThat's own settings are from a newer version", { failOnError = true, savedVariables = { MissedThatDB = { version = 9 } } }, function(ctx)
    local N = open(ctx)
    ctx.ok(shown(ctx, "A newer version saved these settings"), "says why"); ctx.eq(N.Set("look", nil, { rows = 5 }), false, "refused")
    ctx.eq(groupOf(ctx, "combat"), "With the others", "still readable"); layout(ctx, 2); ctx.eq(N.Place("combat", "*new"), false, "no new place"); ctx.eq(next(N.Get().displays), nil, "none made")
end)

ct.test("on screen: in a narrow window the list and the switch go below the name", strict, function(ctx)
    open(ctx); local row = field(ctx, "world"); local wide = row.Refresh(560); local narrow = row.Refresh(300)
    ctx.ok(narrow > wide, "a second line"); ctx.ok(row.group.frame:GetWidth() + row.shown.frame:GetWidth() <= 300, "both fit"); ctx.ok(find(row.shown, "Show on screen"), "the check box says what it does")
end)

ct.test("on screen: the test plan hears which category moved, which layout came, and whether a sample shows", strict, function(ctx)
    local N, heard = open(ctx), {}; ctx.ns.Report = function(key, value) heard[key] = value end
    N.Place("quests", "*new"); ctx.eq(heard["screen.place"], "quests own", "which one"); N.Place("combat", "*new"); ctx.eq(heard["screen.place"], "combat own", "the plan's one")
    N.Arrange("center"); ctx.eq(heard["screen.layout"], "center", "not one group"); N.Arrange("one"); ctx.eq(heard["screen.layout"], "one", "one group")
    N.handle.SetAddon("MissedThat", { muted = true }); ctx.eq(N.Sample(), false, "a muted sample is no success")
end)

ct.test("on screen: says why no sample shows when MissedThat is muted in the library's window", strict, function(ctx)
    local N = open(ctx); N.Sample(); ctx.ok(not shown(ctx, "Samples and lines from chat are muted"), "not muted")
    N.handle.SetAddon("MissedThat", { muted = true }); ctx.advance(0.3); ctx.ok(shown(ctx, "Samples and lines from chat are muted"), "says why")
    local button; for _, row in ipairs(ctx.ns.Settings.window.form.rows) do for _, b in ipairs(row.buttons or {}) do if b.title:GetText() == "More choices for each addon" then button = b end end end
    ctx.ok(button and button:IsVisible(), "the button it names is there, also when no addon sends")
end)

ct.test("on screen: an older copy of the library shows no controls that it does not have", strict, function(ctx)
    LibStub("LibThatThat-1.0").NewLookSettings = nil
    local N = open(ctx); N.Toggle("combat"); group(ctx, "combat", "Own group"); ctx.eq(field(ctx, "combat.look"), nil, "no look"); ctx.ok(field(ctx, "combat.maximum"), "the rest stays")
end)

ct.test("on screen: the icon of MissedThat is known to the library, the same one as on its windows", strict, function(ctx)
    local N, O = open(ctx)
    ctx.ok(N.Source(), "joined")
    local icon = "Interface\\AddOns\\MissedThat\\Media\\icon.tga"
    ctx.eq(N.handle.Get().sources.MissedThat.icon, icon, "notices"); ctx.eq(ctx.ns.Minimap.button.icon:GetTexture(), icon, "minimap button")
end)

ct.test("on screen: the player chooses how long lines from chat stay", strict, function(ctx)
    local N = open(ctx); local S = ctx.ns.Store
    ctx.eq(H.value(ctx, "toasts.time", "Time on screen"), "100", "starts at 100%"); ctx.eq(S.account.noticeTime, nil, "nothing saved yet")
    H.enter(ctx, "toasts.time", "Time on screen", "150"); ctx.eq(S.account.noticeTime, 150, "longer")
    H.enter(ctx, "toasts.time", "Time on screen", "25"); ctx.eq(S.account.noticeTime, 25, "the least")
    H.enter(ctx, "toasts.time", "Time on screen", "200"); ctx.eq(S.account.noticeTime, 200, "the most")
    H.enter(ctx, "toasts.time", "Time on screen", "100"); ctx.eq(S.account.noticeTime, nil, "the start value is not saved")
    field(ctx, "toasts.time").slider:SetValue(152); ctx.eq(S.account.noticeTime, 150, "dragged, in steps of 5"); ctx.advance(0.3)
    field(ctx, "toasts").control:Click(); ctx.eq(field(ctx, "toasts.time"), nil, "not without lines from chat")
end)
